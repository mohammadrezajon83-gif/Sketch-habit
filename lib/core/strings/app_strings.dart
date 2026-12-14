/// All UI text lives here, so Persian can be added later.
class AppStrings {
  AppStrings._();

  static const String appName = 'Sketch Habit';

  static const List<String> monthsShort = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  // Navigation
  static const String navHome = 'Home';
  static const String navSketchbook = 'Sketchbook';
  static const String navProgress = 'Progress';
  static const String navAchievements = 'Achievements';
  static const String navSettings = 'Settings';

  // Placeholder screens
  static const String progressTitle = 'Your progress';
  static const String progressSoon = 'Stats and charts will appear here soon.';
  static const String achievementsTitle = 'Your badges';
  static const String achievementsSoon =
      'Your achievements will be collected here soon.';

  // Settings
  static const String settingsAppearance = 'Appearance';
  static const String settingsTheme = 'Theme';
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String themeSystem = 'System';
  static const String settingsStorage = 'Storage';
  static const String dbLoading = 'Preparing your sketchbook storage...';
  static const String dbError = 'Storage could not start.';

  static String dbReady(int version, int tables) =>
      'Database ready (version $version, $tables tables)';

  // Common
  static const String cancel = 'Cancel';
  static const String retry = 'Try again';
  static const String untitled = 'Untitled';

  // Home
  static const String homeToday = 'Today';
  static const String homeTodayDone = 'You drew today. Well done!';
  static const String homeTodayPending = 'Not drawn yet today';
  static const String homeLogToday = 'Log Today\'s Drawing';
  static const String homeAddAnother = 'Add another drawing';
  static const String homeMessageStart =
      'Draw something small today to start your streak.';
  static const String homeMessageKeep =
      'A quick sketch keeps your streak alive.';
  static const String homeMessageDone = 'Your streak is safe for today.';
  static const String homeLoading = 'Loading your streak...';
  static const String homeError = 'Could not load your streak.';
  static const String statLongest = 'Longest streak';
  static const String statTotalDays = 'Drawing days';

  static String streakDays(int days) =>
      days == 1 ? '1 Day Streak' : '$days Day Streak';

  static String streakCalendarSpan(int days) =>
      'Spans $days calendar days (rest and freeze days included)';

  // Sketchbook
  static const String addDrawing = 'Add drawing';
  static const String searchHint = 'Search title, notes or tags';
  static const String filterFavorites = 'Favorites';
  static const String filterCategory = 'Category';
  static const String filterTag = 'Tag';
  static const String filterAll = 'All';
  static const String sortNewest = 'Newest first';
  static const String sortOldest = 'Oldest first';
  static const String viewGrid = 'Grid view';
  static const String viewList = 'List view';
  static const String sketchbookEmptyTitle = 'No drawings yet';
  static const String sketchbookEmptyMessage =
      'Add your first drawing and start your sketchbook.';
  static const String sketchbookNothingTitle = 'Nothing found';
  static const String sketchbookNothingMessage =
      'Try a different search or clear the filters.';
  static const String noTagsYet = 'No tags yet.';
  static const String loadError = 'Could not load your drawings.';
  static const String missingImage = 'Image file not found';

  // Add / edit
  static const String addDrawingTitle = 'New drawing';
  static const String editDrawingTitle = 'Edit drawing';
  static const String takePhoto = 'Take photo';
  static const String chooseGallery = 'Gallery';
  static const String rotate = 'Rotate';
  static const String noPhotoYet = 'Add a photo of your drawing';
  static const String photoRequired = 'Please add a photo first.';
  static const String fieldTitle = 'Title (optional)';
  static const String fieldNotes = 'Notes (optional)';
  static const String fieldCategory = 'Category';
  static const String categoryNone = 'None';
  static const String fieldTags = 'Tags (separated by commas)';
  static const String fieldDuration = 'Duration (minutes)';
  static const String fieldDate = 'Date';
  static const String fieldFavorite = 'Favorite';
  static const String fieldSkills = 'Skills practiced';
  static const String compressTitle = 'Compress image';
  static const String compressExplain =
      'Off: the full-quality original is kept. On: large photos are '
      'shrunk (max 2048 px) and saved as JPEG. Files are much smaller, '
      'with slightly less detail.';
  static const String rotateExplain =
      'Rotating saves the image again as JPEG at high quality.';
  static const String save = 'Save';
  static const String saving = 'Saving...';

  static String pickError(String details) =>
      'Could not get the photo. $details';

  static String saveError(String details) => 'Could not save. $details';

  // Detail
  static const String detailEdit = 'Edit';
  static const String detailDelete = 'Delete';
  static const String detailFavorite = 'Favorite';
  static const String deleteTitle = 'Delete this drawing?';
  static const String deleteMessage =
      'The image and its details will be removed from this phone. '
      'This cannot be undone.';
  static const String deleteConfirm = 'Delete';
  static const String deleted = 'Drawing deleted';
  static const String notFound = 'This drawing could not be found.';
  static const String compressedCopy = 'Compressed copy';
  static const String labelNotes = 'Notes';
  static const String labelTags = 'Tags';
  static const String labelSkills = 'Skills';

  static String minutesLabel(int minutes) => '$minutes min';

  // Labels for stored ids
  static String categoryLabel(String id) {
    switch (id) {
      case 'anatomy':
        return 'Anatomy';
      case 'portrait':
        return 'Portrait';
      case 'gesture_drawing':
        return 'Gesture Drawing';
      case 'perspective':
        return 'Perspective';
      case 'still_life':
        return 'Still Life';
      case 'objects':
        return 'Objects';
      case 'animals':
        return 'Animals';
      case 'imagination':
        return 'Imagination';
      case 'composition':
        return 'Composition';
      case 'light_and_shadow':
        return 'Light and Shadow';
      default:
        return id;
    }
  }

  static String skillLabel(String id) {
    switch (id) {
      case 'anatomy':
        return 'Anatomy';
      case 'portrait':
        return 'Portrait';
      case 'perspective':
        return 'Perspective';
      case 'gesture_drawing':
        return 'Gesture Drawing';
      case 'composition':
        return 'Composition';
      case 'line_quality':
        return 'Line Quality';
      case 'light_and_shadow':
        return 'Light and Shadow';
      case 'color':
        return 'Color';
      case 'figure_drawing':
        return 'Figure Drawing';
      case 'still_life':
        return 'Still Life';
      default:
        return id;
    }
  }

  // ---------- Calendar and Home (phase 3) ----------
  static const List<String> monthsLong = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> weekdaysShort = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> weekdaysLong = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const String calendarPrev = 'Previous month';
  static const String calendarNext = 'Next month';
  static const String legendDrawn = 'Drawn';
  static const String legendFreeze = 'Freeze';
  static const String legendRest = 'Rest day';
  static const String legendMissed = 'Missed';
  static const String statusDrawn = 'drawing day';
  static const String statusFrozen = 'protected by a Streak Freeze';
  static const String statusRest = 'rest day';
  static const String statusMissed = 'missed day';
  static const String statusToday = 'today, not drawn yet';
  static const String dayEmpty = 'No drawings on this day.';
  static const String dayAddForDate = 'Add a drawing for this day';
  static const String homeTodayDrawings = 'Today\'s drawings';
  static const String quickAdd = 'Add drawing';
  static const String quickSketchbook = 'Sketchbook';
  static const String quickProgress = 'Progress';

  // ---------- Streak Freeze and rules (phase 4) ----------
  static const String streakSettingsTitle = 'Streak & Freezes';
  static const String streakSettingsSubtitle =
      'Rules, rest days and Streak Freezes';
  static const String rulesTitle = 'How your streak works';
  static const List<String> streakRules = <String>[
    'A day counts when you save at least one drawing with an image for that '
        'calendar day. Several drawings on one day count once.',
    'Every day with a drawing adds 1 to your streak.',
    'Each week you choose ONE rest day. On that day you can skip drawing and '
        'keep your streak. A rest day adds nothing to your streak or to your '
        'drawing-day total.',
    'A Streak Freeze protects one day in the same way. It also adds nothing.',
    'Any other missed day sets your current streak back to 0. Your longest '
        'streak record and your total drawing days are never lost.',
    'Today is never a miss. You can still draw before midnight.',
    'If you edit, move or delete a drawing, your current streak is '
        'calculated again. Your longest-streak record only ever goes up.',
  ];

  static const String restDaysTitle = 'Weekly rest days';
  static const String restDaysExplain =
      'Pick the days when you do not plan to draw.';
  static const String restPolicyTitle = 'Rest days keep my streak';
  static const String restPolicyOn =
      'A rest day without a drawing will not break your streak.';
  static const String restPolicyOff =
      'Rest days are ignored. Skipping one breaks your streak.';

  static const String freezeTitle = 'Streak Freezes';
  static const String freezeExplain =
      'A freeze protects exactly one calendar day. You activate it yourself '
      'and it is never used automatically. It can protect today, tomorrow, '
      'or a missed day inside the recovery window. A freeze is not a '
      'drawing day.';
  static const String freezeSettingInitial = 'Starting freezes';
  static const String freezeSettingMax = 'Maximum stored';
  static const String freezeSettingWindow = 'Recovery window (days)';
  static const String freezeSettingEarn = 'Earn a freeze every (streak days)';
  static const String freezeEarnOff = 'Off';
  static const String freezeProtectButton = 'Protect a day';
  static const String freezeHistoryTitle = 'Freeze history';
  static const String freezeHistoryEmpty = 'No freezes used yet.';
  static const String freezeUseButton = 'Use a Streak Freeze';
  static const String freezeConfirmTitle = 'Use a Streak Freeze?';
  static const String freezeConfirmAction = 'Use freeze';

  static String freezeAvailable(int count) =>
      count == 1 ? '1 freeze available' : '$count freezes available';

  static String freezeEarnedInfo(int count) =>
      'Freezes earned so far: $count';

  static String freezeMissedTitle(String date) => 'You missed $date';

  static String freezeMissedBody(int available) => available > 0
      ? 'Use a Streak Freeze to protect this day. You have $available left.'
      : 'You have no Streak Freezes left.';

  static String freezeConfirmMessage(String date, int left) =>
      'This protects $date and uses 1 freeze ($left left). It keeps your '
      'streak alive but does not count as a drawing day.';

  static String freezeUsed(String date) => 'Streak Freeze used for $date';

  static const String freezeErrInvalid = 'That date is not valid.';
  static const String freezeErrTooEarly =
      'You can only protect today, tomorrow, or a day in the past.';
  static const String freezeErrAlreadyDrawn =
      'You already drew on that day, so it needs no freeze.';
  static const String freezeErrAlreadyFrozen =
      'That day is already protected by a freeze.';
  static const String freezeErrRestDay =
      'That day is already a rest day, so it needs no freeze.';
  static const String freezeErrNothingToProtect =
      'There is nothing to protect before your first drawing.';
  static const String freezeErrNoFreezes = 'You have no Streak Freezes left.';

  static String freezeErrTooOld(int window) => window == 0
      ? 'Past days can no longer be protected (the recovery window is 0).'
      : 'A missed day can be protected for up to $window days afterwards.';

  // ---------- Progress (phase 5) ----------
  static const String statCurrentStreak = 'Current streak';
  static const String statTotalDrawings = 'Drawings';
  static const String statSessions = 'Sessions';
  static const String statTime = 'Drawing time';
  static const String statAvgSession = 'Average session';
  static const String statWeek = 'Drawing days this week';
  static const String statMonth = 'Drawing days this month';
  static const String progressLoading = 'Loading your progress...';
  static const String progressError = 'Could not load your progress.';
  static const String progressEmpty =
      'Add a drawing and your charts will appear here.';
  static const String progressNote =
      'Drawing time comes from the minutes you enter on each drawing, and '
      'from the timer once it is added. Practice Activity shows how often '
      'and how long you draw. It does not measure how good your drawings are.';

  static const String heatmapTitle = 'Activity heatmap';
  static const String heatMonth = 'Month';
  static const String heatYear = 'Year';
  static const String heatLess = 'Less';
  static const String heatMore = 'More';
  static const String heatPrev = 'Previous';
  static const String heatNext = 'Next';

  static const String chartDrawingsByMonth = 'Drawings per month';
  static const String chartHoursByMonth = 'Drawing hours per month';
  static const String chartFrequency = 'Drawing days per month';
  static const String chartWeekly = 'Drawing days per week';
  static const String chartCategories = 'Categories';
  static const String chartYearly = 'Drawing days per year';
  static const String chartUncategorized = 'No category';
  static const String chartLast12Months = 'Last 12 months';
  static const String chartLast12Weeks = 'Last 12 weeks, from Monday';

  static String durationLabel(double minutes) {
    if (minutes <= 0) return '0 min';
    if (minutes < 60) return '${minutes.round()} min';
    return '${(minutes / 60).toStringAsFixed(1)} h';
  }

  static String heatmapSummary(String period, int days, int drawings) =>
      '$period: $days drawing days, $drawings drawings';

  static String barLabel(String label, String value) => '$label: $value';

  // ---------- Rest day and fixed freeze rules ----------
  static const String restThisWeekTitle = 'This week\'s rest day';
  static const String restExplain =
      'Choose one rest day each week. On that day you can skip drawing '
      'without losing your streak. Once you choose, it is locked until '
      'next week.';
  static const String restNotChosen =
      'You have not chosen a rest day for this week yet.';
  static const String restPickHint = 'Choose from today until Sunday:';
  static const String restConfirmTitle = 'Choose this rest day?';
  static const String restConfirmAction = 'Choose';
  static const String restPromptTitle = 'Choose this week\'s rest day';
  static const String restPromptBody =
      'Pick one day this week when you can rest without losing your streak.';
  static const String restPromptButton = 'Choose rest day';

  static String restChosen(String date) => 'Rest day this week: $date';

  static String restLockedUntil(String date) =>
      'Locked until next week starts on $date.';

  static String restConfirmMessage(String date) =>
      '$date will be your rest day this week. You cannot change it until '
      'next week.';

  static String restChosenSnack(String date) => 'Rest day set for $date';

  static const String restErrInvalid = 'That date is not valid.';
  static const String restErrNotThisWeek =
      'You can only choose a day in the current week.';
  static const String restErrAlreadyChosen =
      'You already chose a rest day for this week. You can change it when '
      'next week starts.';
  static const String restErrPast =
      'A rest day must be today or a later day this week.';

  static const String freezeRulesTitle = 'Freeze rules';

  static List<String> freezeRulesLines({
    required int start,
    required int every,
    required int baseMax,
    required int bonusMax,
    required int bonusDays,
    required int window,
  }) {
    return <String>[
      'You start with $start Streak Freezes.',
      'Every $every days of streak earns 1 more freeze.',
      'You can keep up to $baseMax freezes. When your streak reaches '
          '$bonusDays days, your limit grows to $bonusMax for good.',
      'A freeze protects one day: today, tomorrow, or a day you missed up '
          'to $window days ago (the recovery window).',
      'You always choose when to use a freeze. It is never used '
          'automatically, and it never counts as a drawing day.',
    ];
  }

  static String freezeLimitLine(int max, bool bonus) => bonus
      ? 'Your limit is $max freezes (bonus unlocked).'
      : 'Your limit is $max freezes.';

  // ---------- Timer (phase 6) ----------
  static const String timerTitle = 'Drawing timer';
  static const String timerGoalTitle = 'Goal (optional)';
  static const String timerNoGoal = 'No goal';
  static const String timerCustom = 'Custom';
  static const String timerStart = 'Start';
  static const String timerPause = 'Pause';
  static const String timerResume = 'Resume';
  static const String timerStop = 'Stop and save';
  static const String timerReset = 'Reset';
  static const String timerPaused = 'Paused';
  static const String timerRunning = 'Drawing...';
  static const String timerGoalReached =
      'Goal reached! Keep going, or stop when you are ready.';
  static const String timerBackgroundNote =
      'The timer keeps counting while the app is closed or the screen is '
      'locked.';
  static const String timerResetTitle = 'Throw this session away?';
  static const String timerResetMessage =
      'The time you counted will not be saved.';
  static const String timerResetConfirm = 'Throw away';
  static const String timerCustomTitle = 'Custom goal';
  static const String timerCustomLabel = 'Minutes (1 to 600)';
  static const String timerCustomSet = 'Set';
  static const String timerHomeCard = 'A drawing session is in progress';
  static const String timerOpen = 'Open timer';
  static const String quickSession = 'Start session';

  static String timerPreset(int minutes) => '$minutes min';

  static String timerCustomChip(int minutes) => 'Custom: $minutes min';

  static String timerGoalLine(String goal, String left) =>
      'Goal $goal, $left left';

  // ---------- Session summary ----------
  static const String summaryTitle = 'Session finished';
  static const String summaryDuration = 'Time (minutes)';
  static const String summaryDurationHelp =
      'Forgot to stop the timer? Correct the time here.';
  static const String summaryNotes = 'Notes about this session (optional)';
  static const String summaryDrawings = 'Drawings from this session';
  static const String summaryNoDrawings = 'No drawings attached yet.';
  static const String summaryAddNew = 'Add a new drawing';
  static const String summaryAttach = 'Attach existing drawings';
  static const String summaryDone = 'Save and finish';
  static const String summarySaved = 'Session saved';

  static String summaryTime(String clock) => 'You drew for $clock';

  // ---------- Picker ----------
  static const String pickerDone = 'Done';
  static const String pickerEmpty = 'No drawings to choose from.';
  static const String pickerAttachTitle = 'Choose drawings';

  static String pickerSelected(int count) => '$count selected';

  // ---------- Prompts (phase 6) ----------
  static const String promptsTitle = 'Drawing prompts';
  static const String promptsTabToday = 'Today';
  static const String promptsTabSaved = 'Saved';
  static const String promptsTabAll = 'All';
  static const String promptsNone = 'No prompt available right now.';
  static const String promptsSavedEmpty =
      'Prompts you save for later will appear here.';
  static const String promptsAllEmpty = 'No prompts match this filter.';
  static const String promptCardTitle = 'Today\'s prompt';
  static const String promptOpen = 'Open';
  static const String promptDrawIt = 'Draw this';
  static const String promptAttach = 'Attach existing drawings';
  static const String promptSave = 'Save for later';
  static const String promptUnsave = 'Remove from saved';
  static const String promptSkip = 'Skip, give me another';
  static const String promptComplete = 'Mark completed';
  static const String promptUncomplete = 'Undo completed';
  static const String promptAttachedTitle = 'Your drawings for this prompt';
  static const String promptNoAttached = 'No drawings yet.';
  static const String promptCustomBadge = 'Mine';
  static const String promptNew = 'New prompt';
  static const String promptEdit = 'Edit prompt';
  static const String promptFieldText = 'Prompt';
  static const String promptFieldCategory = 'Category';
  static const String promptFieldNotes = 'Notes (optional)';
  static const String promptTextRequired = 'Please write the prompt first.';
  static const String promptCategoryRequired = 'Please choose a category.';
  static const String promptDeleteTitle = 'Delete this prompt?';
  static const String promptDeleteMessage =
      'Your drawings are kept. Only the prompt is deleted.';
  static const String promptFilterCategory = 'Category';
  static const String promptFilterStatus = 'Status';
  static const String promptFilterAny = 'All';
  static const String promptSaved = 'Prompt saved';

  static String promptStatusLabel(String status) {
    switch (status) {
      case 'saved':
        return 'Saved';
      case 'skipped':
        return 'Skipped';
      case 'completed':
        return 'Completed';
      default:
        return 'New';
    }
  }

  // ---------- Skills (phase 7) ----------
  static const String skillsTitle = 'Skills';
  static const String skillsSubtitle =
      'Practice Activity and Self-Assessed Confidence';
  static const String skillsPracticeActivity = 'Practice Activity';
  static const String skillsConfidence = 'Self-Assessed Confidence';
  static const String skillsConfidenceHint =
      'Your own rating, from 1 (just starting) to 5 (very confident). '
      'Only you can change it.';
  static const String skillsNote =
      'Practice Activity shows how much you practise a skill. It does not '
      'measure whether you are improving. Only you can judge that.';
  static const String skillsNever = 'Not practised yet';
  static const String skillsNotRated = 'Not rated';
  static const String skillsClear = 'Clear rating';
  static const String skillsRecentDrawings = 'Recent drawings';
  static const String skillsNoDrawings =
      'Tag a drawing with this skill and it will appear here.';
  static const String skillsTimeNote =
      'A timer session\'s time is shared between its drawings.';

  static String skillsDrawings(int n) => n == 1 ? '1 drawing' : '$n drawings';

  static String skillsDays(int n) => n == 1 ? '1 day' : '$n days';

  static String skillsLast(String date) => 'Last practised $date';

  static String skillsRecent(int n) => '$n in the last 30 days';

  static String confidenceLabel(int level) {
    switch (level) {
      case 1:
        return 'Just starting';
      case 2:
        return 'Learning';
      case 3:
        return 'Getting comfortable';
      case 4:
        return 'Confident';
      case 5:
        return 'Very confident';
      default:
        return '';
    }
  }

  // ---------- Achievements (phase 7) ----------
  static const String achNewTitle = 'Well done!';
  static const String achContinue = 'Great';
  static const String achLocked = 'Locked';
  static const String achWeekTitle = 'This week\'s challenges';
  static const String achWeekOptional =
      'Optional. Missing a challenge never costs you anything.';
  static const String challengeCompleted = 'Weekly challenge completed';
  static const String challengeDone = 'Completed';

  static String achUnlockedOf(int a, int b) => '$a of $b unlocked';

  static String achChallengesDone(int n) =>
      n == 1 ? '1 challenge completed' : '$n challenges completed';

  static String achUnlockedOn(String date) => 'Unlocked $date';

  static String achProgress(String value, String target) => '$value / $target';

  static String achievementGroupTitle(String group) {
    switch (group) {
      case 'streak':
        return 'Streaks';
      case 'drawings':
        return 'Drawings';
      case 'time':
        return 'Practice time';
      case 'consistency':
        return 'Consistency';
      case 'challenges':
        return 'Weekly challenges';
      default:
        return group;
    }
  }

  static String achievementTitle(String id) {
    if (id == 'streak_1') return 'First Flame';
    if (id.startsWith('streak_')) return '${id.substring(7)}-Day Streak';
    if (id.startsWith('drawings_')) return '${id.substring(9)} Drawings';
    if (id.startsWith('hours_')) return '${id.substring(6)} Hours of Practice';
    if (id == 'challenges_1') return 'Challenge Accepted';
    if (id.startsWith('challenges_')) {
      return '${id.substring(11)} Challenges Done';
    }
    switch (id) {
      case 'consistency_week_5':
        return 'Five-Day Week';
      case 'consistency_month_20':
        return 'Twenty-Day Month';
      case 'consistency_days_100':
        return '100 Drawing Days';
      case 'consistency_days_365':
        return 'A Year of Drawing';
    }
    return id;
  }

  static String achievementDescription(String id) {
    if (id == 'streak_1') return 'Save your first drawing day.';
    if (id.startsWith('streak_')) return 'Draw ${id.substring(7)} days in a row.';
    if (id.startsWith('drawings_')) return 'Save ${id.substring(9)} drawings.';
    if (id.startsWith('hours_')) {
      return 'Practise for ${id.substring(6)} hours in total.';
    }
    if (id == 'challenges_1') return 'Complete a weekly challenge.';
    if (id.startsWith('challenges_')) {
      return 'Complete ${id.substring(11)} weekly challenges.';
    }
    switch (id) {
      case 'consistency_week_5':
        return 'Draw on 5 different days in one week.';
      case 'consistency_month_20':
        return 'Draw on 20 different days in one month.';
      case 'consistency_days_100':
        return 'Draw on 100 different days.';
      case 'consistency_days_365':
        return 'Draw on 365 different days.';
    }
    return '';
  }

  // ---------- Weekly challenges (phase 8) ----------
  static const String quickChallenges = 'Challenges';

  static String challengeTitle(String key, int target) {
    switch (key) {
      case 'sessions_5':
        return 'Draw in $target sessions';
      case 'portraits_7':
        return 'Draw $target portraits';
      case 'gestures_10':
        return 'Make $target gesture drawings';
      case 'anatomy_days_4':
        return 'Practise anatomy on $target different days';
      case 'minutes_120':
        return 'Draw for $target minutes';
      case 'drawings_5':
        return 'Save $target drawings';
      case 'days_5':
        return 'Draw on $target different days';
    }
    return key;
  }

  static String challengeProgress(int progress, int target) =>
      '${progress > target ? target : progress} / $target';

  // ---------- Mood and energy (phase 8) ----------
  static const String moodTitle = 'Mood & energy';
  static const String moodNote =
      'Private, and only for your own reflection. This is not medical or '
      'psychological advice.';
  static const String moodHowFelt = 'How did it feel? (optional, private)';
  static const String moodEnergy = 'Energy';
  static const String moodEnergyHelp = '1 = very low, 5 = very high';
  static const String moodLogButton = 'Log how I feel';
  static const String moodSheetTitle = 'How are you feeling?';
  static const String moodSave = 'Save';
  static const String moodSaved = 'Saved privately';
  static const String moodNoData =
      'Log your mood after a session, or from here, to see your own patterns.';
  static const String moodAvgSession = 'Average session length by mood';
  static const String moodEnergyChart = 'Average drawings per day, by energy';

  static String moodMostCommon(String label, int count) =>
      'Most common mood: $label ($count)';

  static String moodMinutes(double minutes) => '${minutes.round()} min';

  static String moodLabel(String id) {
    switch (id) {
      case 'calm':
        return 'Calm';
      case 'focused':
        return 'Focused';
      case 'inspired':
        return 'Inspired';
      case 'tired':
        return 'Tired';
      case 'frustrated':
        return 'Frustrated';
      case 'low_energy':
        return 'Low Energy';
      default:
        return id;
    }
  }

  // ---------- Memories (phase 9) ----------
  static const String memoriesTitle = 'Memories';
  static const String memCompare = 'Before & after';
  static const String memCompareSub = 'Put two drawings side by side';
  static const String memOnThisDay = 'On this day';
  static const String memOnThisDaySub = 'Drawings from earlier months and years';
  static const String memRecaps = 'Monthly recaps';
  static const String memRecapsSub = 'Review and keep your months';
  static const String memTimeline = 'Art timeline';
  static const String memTimelineSub = 'Your journey, month by month';

  static const String compareChoose = 'Choose a drawing';
  static const String compareFirstLatest = 'First vs latest';
  static const String compareAnyCategory = 'Any category';
  static const String compareSwap = 'Swap sides';
  static const String compareNeedTwo = 'Choose two drawings to compare them.';
  static const String compareNoPair =
      'There are not enough drawings for this comparison yet.';
  static const String compareBefore = 'Before';
  static const String compareAfter = 'After';
  static const String compareChange = 'Change';

  static String apartLabel(int days) {
    if (days < 31) return days == 1 ? '1 day apart' : '$days days apart';
    if (days < 365) return '${days ~/ 30} months apart';
    return '${(days / 365).toStringAsFixed(1)} years apart';
  }

  static const String onThisDayEmpty =
      'No drawings from earlier months on this day yet. They will appear here '
      'as your sketchbook grows.';
  static const String onThisDayOpen = 'Open';
  static const String onThisDayCompare = 'Compare with my latest';

  static String agoLabel(int months) {
    if (months < 12) return months == 1 ? '1 month ago' : '$months months ago';
    final int years = months ~/ 12;
    final int rest = months % 12;
    final String y = years == 1 ? '1 year' : '$years years';
    if (rest == 0) return '$y ago';
    return '$y and ${rest == 1 ? '1 month' : '$rest months'} ago';
  }

  static String onThisDayCard(int count) => count == 1
      ? 'On this day: 1 drawing from the past'
      : 'On this day: $count drawings from the past';

  static const String recapsTitle = 'Monthly recaps';
  static const String recapsEmpty = 'Your monthly recaps will appear here.';
  static const String recapDraft = 'Draft';
  static const String recapFinal = 'Final';
  static const String recapInProgress = 'In progress';
  static const String recapDraftNote =
      'This is a draft. Review your highlights, then mark it as final.';
  static const String recapFinalNote =
      'This recap is final. Reopen it if you want to change the highlights.';
  static const String recapStatDrawings = 'Drawings';
  static const String recapStatDays = 'Drawing days';
  static const String recapStatTime = 'Drawing time';
  static const String recapStatStreak = 'Longest streak this month';
  static const String recapTop = 'Most practised';
  static const String recapFavorites = 'Favorites';
  static const String recapMilestones = 'Milestones';
  static const String recapHighlights = 'Highlights';
  static const String recapChoose = 'Choose highlights';
  static const String recapSuggested =
      'Suggested for you. Change them if you like.';
  static const String recapFinalize = 'Mark as final';
  static const String recapReopen = 'Reopen to edit';
  static const String recapNoData = 'No drawings in this month.';
  static const String recapChooseTitle = 'Choose up to 6 highlights';
  static const String recapTooMany = 'Only the first 6 were kept.';

  static String recapReady(String month) =>
      'Your $month recap is ready to review';

  static String recapChallenges(int n) =>
      n == 1 ? '1 weekly challenge completed' : '$n weekly challenges completed';

  static const String timelineTitle = 'Art timeline';
  static const String timelineEmpty =
      'Your timeline starts with your first drawing. You can also add your own '
      'events, like starting a course.';
  static const String timelineAddEvent = 'Add an event';
  static const String timelineEditEvent = 'Edit event';
  static const String timelineEventTitle = 'What happened?';
  static const String timelineEventNotes = 'Notes (optional)';
  static const String timelineEventDate = 'Date';
  static const String timelineEventRequired = 'Please write what happened.';
  static const String timelineEventDeleteTitle = 'Delete this event?';

  static String timelineSummary(int drawings, int days) =>
      '${drawings == 1 ? '1 drawing' : '$drawings drawings'} on '
      '${days == 1 ? '1 day' : '$days days'}';

  static String timelineMore(int n) => '+$n more';

  // ---------- Backup and export (phase 10) ----------
  static const String dataTitle = 'Backup & export';
  static const String dataSubtitle = 'Backup, restore and export your sketchbook';
  static const String dataBackupTitle = 'Backup';
  static const String dataBackupInfo =
      'One ZIP file with all your drawings, streaks, achievements and notes. '
      'Keep it anywhere you like. The app never needs the internet or an account.';
  static const String dataBackupButton = 'Create a backup';
  static const String dataRestoreButton = 'Restore from a backup';
  static const String dataRestoreTitle = 'Restore this backup?';
  static const String dataRestoreWarning =
      'Everything on this phone will be replaced by the backup. '
      'If something goes wrong, nothing is changed.';
  static const String dataRestoreConfirm = 'Replace everything';
  static const String dataRestoreDone = 'Restore finished';
  static const String dataWorkingBackup = 'Creating your backup...';
  static const String dataWorkingRestore = 'Restoring... please wait.';
  static const String dataWorkingExport = 'Preparing your file...';
  static const String dataExportTitle = 'Export';
  static const String dataExportSketchbook = 'Whole sketchbook (ZIP)';
  static const String dataExportSelected = 'Selected drawings (ZIP)';
  static const String dataExportStats = 'Activity statistics (CSV)';
  static const String dataExportBook = 'Annual art book (PDF)';
  static const String dataExportRecap = 'Export as PDF';
  static const String dataPickDrawings = 'Choose drawings to export';
  static const String dataNothingChosen = 'No drawings were chosen.';
  static const String dataPdfNote =
      'The PDF uses simple Latin letters. Other letters are shown as "?".';

  static String dataBackupCreated(String size) => 'Backup ready ($size)';

  static String dataBackupInfoLine(String date, int drawings, int rows) =>
      'Made on $date\n$drawings drawings, $rows records';

  static String dataMissingFiles(int n) => n == 1
      ? '1 image is missing from this backup. It will show as "image not found".'
      : '$n images are missing from this backup. They will show as "image not found".';

  static String dataReport(int rows, int files, int missing, int duplicates) {
    final StringBuffer b = StringBuffer('$rows records and $files image files restored.');
    if (missing > 0) b.write('\n$missing images were missing in the backup.');
    if (duplicates > 0) b.write('\n$duplicates duplicate records were skipped.');
    return b.toString();
  }

  static String sizeLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ---------- Annual book ----------
  static const String bookTitle = 'My Art Journey';
  static const String bookYear = 'Year';
  static const String bookNoYears = 'Your art book needs at least one drawing.';
  static const String bookReview =
      'Review first. The book uses the favorites and the monthly highlights '
      'below. Change them if you like, then create the PDF.';
  static const String bookFavorites = 'Favorites of the year';
  static const String bookChooseFavorites = 'Choose favorites';
  static const String bookMonths = 'Monthly highlights';
  static const String bookReviewMonth = 'Review';
  static const String bookCreate = 'Create the PDF';
  static const String bookWorking = 'Creating your art book...';
  static const String bookFavoritesPickTitle = 'Choose up to 12 favorites';

  // ---------- Reminders (notifications) ----------
  static const String remindersTitle = 'Reminders';
  static const String remindersSubtitle = 'Gentle reminders and timer alerts';
  static const String remindersEnable = 'Daily reminder';
  static const String remindersEnableHelp =
      'A friendly nudge at the time you choose. Nothing is sent while this is off.';
  static const String remindersTime = 'Time';
  static const String remindersDays = 'Days';
  static const String remindersMessage = 'Your own message (optional)';
  static const String remindersMessageHelp =
      'Leave empty to use gentle messages like "Your sketchbook is waiting for you."';
  static const String remindersSaveMessage = 'Save message';
  static const String remindersTimerAlert = 'Timer goal alert';
  static const String remindersTimerHelp =
      'Tells you when your timer goal is reached, even if the app is closed.';
  static const String remindersTest = 'Send a test notification';
  static const String remindersDenied =
      'Notifications are not allowed. Allow them for Sketch Habit in your '
      'phone settings, then try again.';
  static const String remindersMessageSaved = 'Message saved';
  static const String remindersSkipNote =
      'If you already drew today, today\'s reminder is skipped.';

  // ---------- About and privacy ----------
  static const String aboutTitle = 'About';
  static const String aboutSubtitle = 'Version and what this app is';
  static const String appVersionLabel = 'Version 0.10.0';
  static const String aboutText =
      'Sketch Habit is a personal sketchbook and a gentle daily drawing habit. '
      'It is free, has no ads, and does not need an account.';
  static const String aboutHonest =
      'Practice Activity shows how often and how long you draw. It does not '
      'judge your drawings or measure your skill.';
  static const String privacyTitle = 'Privacy';
  static const String privacySubtitle = 'Your data stays on this phone';
  static const List<String> privacyLines = <String>[
    'All your drawings, notes and statistics are stored only on this phone.',
    'There is no account, no server and no tracking. The app works fully '
        'without internet.',
    'Photos are kept in the app\'s private folder. Other apps cannot read them.',
    'Backups and exports are files YOU create and choose where to keep. The '
        'app never uploads them anywhere.',
    'Reminders are scheduled by your phone. They never leave your phone.',
    'Mood and energy notes are private and only used for your own reflection.',
    'If you delete the app, its data is deleted too. Make a backup first if '
        'you want to keep your sketchbook.',
  ];

  // ---------- Home screen widget ----------
  static const String widgetDrawn = 'Drawn today \u2713';
  static const String widgetNotYet = 'Not drawn yet today';
  static const String widgetAdd = '+ Add drawing';

  static String widgetStreak(int days) =>
      days == 1 ? '\u{1F525} 1 day' : '\u{1F525} $days days';
}
