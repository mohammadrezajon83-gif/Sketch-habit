/// Database schema versions.
///
/// Rule: NEVER edit an old version. To change the database later,
/// add a new list at the end and raise [latestSchemaVersion] by one.
const int latestSchemaVersion = 4;

const List<List<String>> schemaMigrations = [
  // ---------- Version 1 ----------
  [
    '''
CREATE TABLE app_settings (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
)''',
    '''
CREATE TABLE drawing_sessions (
  id TEXT PRIMARY KEY NOT NULL,
  activity_date TEXT NOT NULL,
  started_at TEXT NOT NULL,
  ended_at TEXT,
  paused_at TEXT,
  paused_total_seconds INTEGER NOT NULL DEFAULT 0,
  duration_seconds INTEGER NOT NULL DEFAULT 0,
  goal_seconds INTEGER,
  status TEXT NOT NULL DEFAULT 'running',
  notes TEXT NOT NULL DEFAULT ''
)''',
    '''
CREATE TABLE drawing_prompts (
  id TEXT PRIMARY KEY NOT NULL,
  text TEXT NOT NULL,
  category TEXT NOT NULL,
  notes TEXT NOT NULL DEFAULT '',
  is_custom INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'new',
  shown_date TEXT,
  completed_at TEXT,
  created_at TEXT NOT NULL
)''',
    '''
CREATE TABLE drawings (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  image_path TEXT NOT NULL,
  thumbnail_path TEXT,
  is_compressed INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  activity_date TEXT NOT NULL,
  duration_minutes INTEGER NOT NULL DEFAULT 0,
  category TEXT,
  notes TEXT NOT NULL DEFAULT '',
  is_favorite INTEGER NOT NULL DEFAULT 0,
  session_id TEXT REFERENCES drawing_sessions(id) ON DELETE SET NULL,
  prompt_id TEXT REFERENCES drawing_prompts(id) ON DELETE SET NULL
)''',
    '''
CREATE TABLE drawing_tags (
  drawing_id TEXT NOT NULL REFERENCES drawings(id) ON DELETE CASCADE,
  tag TEXT NOT NULL,
  PRIMARY KEY (drawing_id, tag)
)''',
    '''
CREATE TABLE drawing_skills (
  drawing_id TEXT NOT NULL REFERENCES drawings(id) ON DELETE CASCADE,
  skill_id TEXT NOT NULL,
  PRIMARY KEY (drawing_id, skill_id)
)''',
    '''
CREATE TABLE drawing_activities (
  activity_date TEXT PRIMARY KEY NOT NULL,
  created_at TEXT NOT NULL
)''',
    '''
CREATE TABLE streak_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  event_type TEXT NOT NULL,
  streak_length INTEGER NOT NULL,
  start_date TEXT,
  end_date TEXT,
  recorded_at TEXT NOT NULL
)''',
    '''
CREATE TABLE streak_freezes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  protected_date TEXT NOT NULL UNIQUE,
  used_at TEXT NOT NULL
)''',
    '''
CREATE TABLE rest_days (
  weekday INTEGER PRIMARY KEY NOT NULL CHECK (weekday BETWEEN 1 AND 7)
)''',
    '''
CREATE TABLE achievements (
  achievement_id TEXT PRIMARY KEY NOT NULL,
  unlocked_at TEXT NOT NULL
)''',
    '''
CREATE TABLE user_skills (
  skill_id TEXT PRIMARY KEY NOT NULL,
  confidence INTEGER CHECK (confidence IS NULL OR confidence BETWEEN 1 AND 5),
  updated_at TEXT NOT NULL
)''',
    '''
CREATE TABLE weekly_challenges (
  id TEXT PRIMARY KEY NOT NULL,
  challenge_key TEXT NOT NULL,
  week_start TEXT NOT NULL,
  target INTEGER NOT NULL,
  completed_at TEXT,
  UNIQUE (challenge_key, week_start)
)''',
    '''
CREATE TABLE mood_entries (
  id TEXT PRIMARY KEY NOT NULL,
  activity_date TEXT NOT NULL,
  session_id TEXT REFERENCES drawing_sessions(id) ON DELETE SET NULL,
  mood TEXT NOT NULL,
  energy INTEGER CHECK (energy IS NULL OR energy BETWEEN 1 AND 5),
  created_at TEXT NOT NULL
)''',
    'CREATE INDEX idx_drawings_activity_date ON drawings(activity_date)',
    'CREATE INDEX idx_drawings_created_at ON drawings(created_at)',
    'CREATE INDEX idx_drawings_category ON drawings(category)',
    'CREATE INDEX idx_drawings_favorite ON drawings(is_favorite)',
    'CREATE INDEX idx_drawing_tags_tag ON drawing_tags(tag)',
    'CREATE INDEX idx_drawing_skills_skill ON drawing_skills(skill_id)',
    'CREATE INDEX idx_sessions_activity_date ON drawing_sessions(activity_date)',
    'CREATE INDEX idx_prompts_category ON drawing_prompts(category)',
    'CREATE INDEX idx_mood_activity_date ON mood_entries(activity_date)',
  ],
  // ---------- Version 2 ----------
  // Streak Freezes the user has EARNED (usage stays in streak_freezes).
  [
    '''
CREATE TABLE freeze_grants (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  grant_key TEXT NOT NULL UNIQUE,
  reason TEXT NOT NULL,
  granted_at TEXT NOT NULL
)''',
  ],
  // ---------- Version 3 ----------
  // ONE rest day per week, chosen by the user and then locked.
  // (The old rest_days table stays in place, unused, so no data is lost.)
  [
    '''
CREATE TABLE weekly_rest_days (
  week_start TEXT PRIMARY KEY NOT NULL,
  rest_date TEXT NOT NULL UNIQUE,
  chosen_at TEXT NOT NULL
)''',
  ],
  // ---------- Version 4 ----------
  // Monthly recaps (the user's chosen highlights and "final" state) and
  // personal art events for the timeline.
  [
    '''
CREATE TABLE monthly_recaps (
  month_key TEXT PRIMARY KEY NOT NULL,
  highlights TEXT NOT NULL DEFAULT '',
  finalized_at TEXT
)''',
    '''
CREATE TABLE art_events (
  id TEXT PRIMARY KEY NOT NULL,
  event_date TEXT NOT NULL,
  title TEXT NOT NULL,
  notes TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL
)''',
    'CREATE INDEX idx_art_events_date ON art_events(event_date)',
  ],
];
