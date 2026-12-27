import Foundation

/// Oxford Daily 30/40 Schedule, Pace Switching, Half-Load & Legacy Migration methods on IOSEnglishStudioCoordinator.
extension IOSEnglishStudioCoordinator {
    var todayVnKey: String { IOSOxfordSrsEngine.vnTodayKey() }

    var activeSessionSlot: IOSOxfordSessionSlot? {
        guard oxfordCourse.isActivated, !oxfordSchedule.isEmpty else { return nil }
        let idx = min(max(0, oxfordCourse.activeSessionNumber - 1), oxfordSchedule.count - 1)
        return oxfordSchedule[idx]
    }

    var viewingSessionSlot: IOSOxfordSessionSlot? {
        guard oxfordCourse.isActivated, !oxfordSchedule.isEmpty else { return nil }
        let idx = min(max(0, viewingSessionNumber - 1), oxfordSchedule.count - 1)
        return oxfordSchedule[idx]
    }

    func rebuildOxfordSchedule() {
        let ox = IOSOxfordCatalog.shared
        ox.ensureLoaded()
        let validIds = Set(ox.core3000.map(\.id))
        oxfordSchedule = IOSOxfordScheduleEngine.buildSchedule(
            orderedParts: ox.parts,
            validWordIds: validIds,
            plan: oxfordCourse.plan,
            startLessonDay: oxfordCourse.startLessonDay,
            preKnownIds: [],
            sessionLoadChoices: oxfordCourse.sessionLoadChoices,
            lockedSessionIds: oxfordCourse.lockedSessionWordIds
        )
        let maxSess = max(1, oxfordSchedule.count)
        oxfordCourse.activeSessionNumber = min(max(1, oxfordCourse.activeSessionNumber), maxSess)
        viewingSessionNumber = min(max(1, viewingSessionNumber), maxSess)
        syncSelectedSliceForViewingSession()
    }

    func activateOxfordCourse(plan: IOSOxfordPacePlan, showMilestoneC: Bool, startLessonDay: Int) {
        oxfordCourse.isActivated = true
        oxfordCourse.plan = plan
        oxfordCourse.showDay90Milestone = showMilestoneC
        oxfordCourse.startLessonDay = max(1, startLessonDay)
        oxfordCourse.activeSessionNumber = 1
        viewingSessionNumber = 1
        selectedTodaySliceIdx = 0
        vocabSubMode = 0
        rebuildOxfordSchedule()
        saveOxfordCourse()
    }

    func openOxfordTodayFromOverview() {
        vocabSubMode = 0
        if oxfordCourse.isActivated {
            if oxfordSchedule.isEmpty { rebuildOxfordSchedule() }
            for slot in oxfordSchedule where slot.sessionNumber >= oxfordCourse.activeSessionNumber {
                if !slot.isReviewOnly && slot.newWordIds.contains(where: { oxfordCourse.cards[$0] == nil }) {
                    oxfordCourse.activeSessionNumber = slot.sessionNumber
                    break
                } else if slot.isReviewOnly && !oxfordCourse.completedSessions.contains(slot.sessionNumber) {
                    oxfordCourse.activeSessionNumber = slot.sessionNumber
                    break
                }
            }
            viewingSessionNumber = oxfordCourse.activeSessionNumber
            syncSelectedSliceForViewingSession()
        }
        activeTab = IOSEnglishTabId.vocab
    }

    func inspectOxfordSession(_ number: Int) {
        guard !oxfordSchedule.isEmpty else { return }
        viewingSessionNumber = min(max(1, number), oxfordSchedule.count)
        syncSelectedSliceForViewingSession()
    }

    func jumpToActiveOxfordSession() {
        viewingSessionNumber = oxfordCourse.activeSessionNumber
        syncSelectedSliceForViewingSession()
    }

    func syncSelectedSliceForViewingSession() {
        guard let slot = viewingSessionSlot, !slot.partSlices.isEmpty else { selectedTodaySliceIdx = 0; return }
        if let firstUnfinished = slot.partSlices.firstIndex(where: { sl in sl.sliceWordIds.contains { oxfordCourse.cards[$0] == nil } }) {
            selectedTodaySliceIdx = firstUnfinished
        } else {
            selectedTodaySliceIdx = min(max(0, selectedTodaySliceIdx), slot.partSlices.count - 1)
        }
    }

    func setViewingSessionLoadChoice(_ choice: IOSOxfordLoadChoice) {
        guard oxfordCourse.isActivated else { return }
        let targetSess = viewingSessionNumber
        let ox = IOSOxfordCatalog.shared
        let validIds = Set(ox.core3000.map(\.id))
        let prevFull = IOSOxfordScheduleEngine.buildSchedule(
            orderedParts: ox.parts, validWordIds: validIds, plan: oxfordCourse.plan,
            startLessonDay: oxfordCourse.startLessonDay, lockedSessionIds: oxfordCourse.lockedSessionWordIds
        )
        oxfordCourse.sessionLoadChoices[targetSess] = choice
        oxfordCourse.lockedSessionWordIds.removeValue(forKey: targetSess)
        rebuildOxfordSchedule()
        if choice != .keepPlan, targetSess <= prevFull.count, let curSlot = viewingSessionSlot {
            let alreadyLearned = prevFull[targetSess - 1].newWordIds.filter { oxfordCourse.cards[$0] != nil }
            if alreadyLearned.count > curSlot.newWordIds.count {
                oxfordCourse.lockedSessionWordIds[targetSess] = alreadyLearned
                rebuildOxfordSchedule()
            }
        }
        saveOxfordCourse()
    }

    func switchOxfordPace(_ nextPlan: IOSOxfordPacePlan) {
        guard oxfordCourse.isActivated, oxfordCourse.plan != nextPlan else { return }
        if oxfordSchedule.isEmpty { rebuildOxfordSchedule() }
        for s in 1..<oxfordCourse.activeSessionNumber where s <= oxfordSchedule.count {
            if oxfordCourse.lockedSessionWordIds[s] == nil {
                oxfordCourse.lockedSessionWordIds[s] = oxfordSchedule[s - 1].newWordIds
            }
        }
        if let curSlot = activeSessionSlot {
            let learnedHere = curSlot.newWordIds.filter { oxfordCourse.cards[$0] != nil }
            if !learnedHere.isEmpty {
                oxfordCourse.lockedSessionWordIds[oxfordCourse.activeSessionNumber] = learnedHere
                oxfordCourse.completedSessions.insert(oxfordCourse.activeSessionNumber)
                oxfordCourse.activeSessionNumber += 1
            }
        }
        oxfordCourse.plan = nextPlan
        viewingSessionNumber = oxfordCourse.activeSessionNumber
        rebuildOxfordSchedule()
        saveOxfordCourse()
    }

    func markOxfordWordLearned(_ wordId: String, hard: Bool = false) {
        let today = todayVnKey
        IOSOxfordSrsEngine.markIntroduced(&oxfordCourse, wordId: wordId, todayVn: today)
        if hard {
            IOSOxfordSrsEngine.recordRecall(&oxfordCourse, wordId: wordId, grade: .wrongOrPeeked, todayVn: today, answerToken: UUID().uuidString, isFirstAttemptInSession: false)
        }
        if let slot = activeSessionSlot, !slot.isReviewOnly, slot.newWordIds.allSatisfy({ oxfordCourse.cards[$0] != nil }) {
            oxfordCourse.completedSessions.insert(slot.sessionNumber)
        }
        saveOxfordCourse()
    }

    func gradeDueOxfordCard(_ wordId: String, grade: IOSOxfordRecallGrade) {
        IOSOxfordSrsEngine.recordRecall(&oxfordCourse, wordId: wordId, grade: grade, todayVn: todayVnKey, answerToken: UUID().uuidString)
        saveOxfordCourse()
    }

    func migrateLegacyStatesIfNeeded(currentLessonDay: Int, legacyEssays: [Int: String]) {
        if !FileManager.default.fileExists(atPath: dir.appendingPathComponent("oxford-course.v2.json").path),
           let v1: IOSLegacyOxfordSrsStateV1 = loadJSON("oxford-srs.v1.json"), !v1.cards.isEmpty {
            oxfordCourse = IOSOxfordSrsEngine.migrateFromLegacyV1(v1, currentLessonDay: currentLessonDay, todayVn: todayVnKey)
            viewingSessionNumber = oxfordCourse.activeSessionNumber
            saveOxfordCourse()
        }
        guard !writingState.legacyMigrated else { return }
        writingState.legacyMigrated = true
        for (day, txt) in legacyEssays {
            let clean = txt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let cls = IOSIeltsWritingCatalog.classifyLegacyDraft(clean)
            if (cls == 1 || cls == 2), let b = IOSIeltsWritingCatalog.shared.bundle(forDay: day) {
                let pid = cls == 1 ? b.Task1.PromptId : b.Task2.PromptId
                let sk = IOSIeltsWritingCatalog.makeSlotKey(lessonId: b.LessonId, taskNumber: cls, promptId: pid)
                if writingState.slots[sk] == nil {
                    writingState.slots[sk] = IOSIeltsWritingSlotRecord(slotKey: sk, lessonId: b.LessonId, dayNumber: day, taskNumber: cls, promptId: pid, draftText: clean, wordCount: IOSIeltsWritingCatalog.countWords(clean))
                }
            } else { writingState.unclassifiedLegacyDrafts[day] = clean }
        }
        saveWritingState()
    }
}
