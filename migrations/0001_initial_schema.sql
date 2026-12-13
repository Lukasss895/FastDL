PRAGMA foreign_keys = ON;

-- Players authenticated/identified by SteamID.
CREATE TABLE IF NOT EXISTS players (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    steam_id TEXT NOT NULL UNIQUE,
    persona_name TEXT,
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    last_seen_at TEXT
);

-- Static item/skin definitions. One row represents an item definition or skin variant.
CREATE TABLE IF NOT EXISTS item_definitions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    item_def_index INTEGER NOT NULL,
    name TEXT NOT NULL,
    item_type TEXT NOT NULL CHECK (item_type IN (
        'weapon', 'knife', 'glove', 'sticker', 'patch', 'graffiti',
        'music_kit', 'case', 'key', 'agent', 'collectible', 'other'
    )),
    weapon_type TEXT,
    paint_kit INTEGER,
    rarity INTEGER,
    quality INTEGER,
    is_tradable INTEGER NOT NULL DEFAULT 1 CHECK (is_tradable IN (0, 1)),
    is_marketable INTEGER NOT NULL DEFAULT 0 CHECK (is_marketable IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    UNIQUE (item_def_index, paint_kit, name)
);

-- One physical item in one player's inventory.
CREATE TABLE IF NOT EXISTS inventory_items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    player_id INTEGER NOT NULL,
    item_definition_id INTEGER NOT NULL,
    inventory_position INTEGER,
    paint_wear REAL CHECK (paint_wear IS NULL OR (paint_wear >= 0.0 AND paint_wear <= 1.0)),
    paint_seed INTEGER CHECK (paint_seed IS NULL OR (paint_seed >= 0 AND paint_seed <= 1000)),
    stattrak_count INTEGER CHECK (stattrak_count IS NULL OR stattrak_count >= 0),
    custom_name TEXT,
    custom_description TEXT,
    is_equipped INTEGER NOT NULL DEFAULT 0 CHECK (is_equipped IN (0, 1)),
    is_tradable INTEGER NOT NULL DEFAULT 1 CHECK (is_tradable IN (0, 1)),
    is_marketable INTEGER NOT NULL DEFAULT 0 CHECK (is_marketable IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    FOREIGN KEY (player_id) REFERENCES players(id) ON DELETE CASCADE,
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT
);

-- Loadout slots. A slot points to an item currently owned by the player.
CREATE TABLE IF NOT EXISTS loadout_slots (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    player_id INTEGER NOT NULL,
    team INTEGER NOT NULL DEFAULT 0 CHECK (team IN (0, 2, 3)),
    slot_type TEXT NOT NULL,
    slot_index INTEGER NOT NULL DEFAULT 0,
    inventory_item_id INTEGER NOT NULL,
    updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    FOREIGN KEY (player_id) REFERENCES players(id) ON DELETE CASCADE,
    FOREIGN KEY (inventory_item_id) REFERENCES inventory_items(id) ON DELETE CASCADE,
    UNIQUE (player_id, team, slot_type, slot_index)
);

-- Cases available in the game.
CREATE TABLE IF NOT EXISTS cases (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    item_definition_id INTEGER NOT NULL UNIQUE,
    name TEXT NOT NULL,
    key_item_definition_id INTEGER,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT,
    FOREIGN KEY (key_item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT
);

-- Possible rewards from a case, with weights used by the GC.
CREATE TABLE IF NOT EXISTS case_rewards (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id INTEGER NOT NULL,
    item_definition_id INTEGER NOT NULL,
    reward_weight INTEGER NOT NULL DEFAULT 1 CHECK (reward_weight > 0),
    min_stattrak_count INTEGER,
    max_stattrak_count INTEGER,
    FOREIGN KEY (case_id) REFERENCES cases(id) ON DELETE CASCADE,
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT,
    UNIQUE (case_id, item_definition_id)
);

-- Immutable history of case openings.
CREATE TABLE IF NOT EXISTS case_openings (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    player_id INTEGER NOT NULL,
    case_id INTEGER NOT NULL,
    case_inventory_item_id INTEGER,
    key_inventory_item_id INTEGER,
    reward_inventory_item_id INTEGER,
    result_item_definition_id INTEGER NOT NULL,
    result_paint_wear REAL,
    result_paint_seed INTEGER,
    result_stattrak_count INTEGER,
    opened_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    FOREIGN KEY (player_id) REFERENCES players(id) ON DELETE CASCADE,
    FOREIGN KEY (case_id) REFERENCES cases(id) ON DELETE RESTRICT,
    FOREIGN KEY (case_inventory_item_id) REFERENCES inventory_items(id) ON DELETE SET NULL,
    FOREIGN KEY (key_inventory_item_id) REFERENCES inventory_items(id) ON DELETE SET NULL,
    FOREIGN KEY (reward_inventory_item_id) REFERENCES inventory_items(id) ON DELETE SET NULL,
    FOREIGN KEY (result_item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT
);

-- Trade-up recipes define eligible input/output definitions.
CREATE TABLE IF NOT EXISTS tradeup_recipes (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    input_rarity INTEGER NOT NULL,
    output_rarity INTEGER NOT NULL,
    required_items INTEGER NOT NULL DEFAULT 10 CHECK (required_items > 0),
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE TABLE IF NOT EXISTS tradeup_recipe_inputs (
    recipe_id INTEGER NOT NULL,
    item_definition_id INTEGER NOT NULL,
    FOREIGN KEY (recipe_id) REFERENCES tradeup_recipes(id) ON DELETE CASCADE,
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT,
    PRIMARY KEY (recipe_id, item_definition_id)
);

CREATE TABLE IF NOT EXISTS tradeup_recipe_outputs (
    recipe_id INTEGER NOT NULL,
    item_definition_id INTEGER NOT NULL,
    output_weight INTEGER NOT NULL DEFAULT 1 CHECK (output_weight > 0),
    FOREIGN KEY (recipe_id) REFERENCES tradeup_recipes(id) ON DELETE CASCADE,
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT,
    PRIMARY KEY (recipe_id, item_definition_id)
);

-- Immutable trade-up history.
CREATE TABLE IF NOT EXISTS tradeups (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    player_id INTEGER NOT NULL,
    recipe_id INTEGER,
    output_inventory_item_id INTEGER,
    output_item_definition_id INTEGER NOT NULL,
    output_paint_wear REAL,
    output_paint_seed INTEGER,
    output_stattrak_count INTEGER,
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    FOREIGN KEY (player_id) REFERENCES players(id) ON DELETE CASCADE,
    FOREIGN KEY (recipe_id) REFERENCES tradeup_recipes(id) ON DELETE SET NULL,
    FOREIGN KEY (output_inventory_item_id) REFERENCES inventory_items(id) ON DELETE SET NULL,
    FOREIGN KEY (output_item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS tradeup_inputs (
    tradeup_id INTEGER NOT NULL,
    inventory_item_id INTEGER,
    item_definition_id INTEGER NOT NULL,
    FOREIGN KEY (tradeup_id) REFERENCES tradeups(id) ON DELETE CASCADE,
    FOREIGN KEY (inventory_item_id) REFERENCES inventory_items(id) ON DELETE SET NULL,
    FOREIGN KEY (item_definition_id) REFERENCES item_definitions(id) ON DELETE RESTRICT,
    PRIMARY KEY (tradeup_id, item_definition_id, inventory_item_id)
);

-- Useful indexes for the GC API and inventory queries.
CREATE INDEX IF NOT EXISTS idx_players_last_seen
    ON players(last_seen_at);

CREATE INDEX IF NOT EXISTS idx_inventory_player
    ON inventory_items(player_id, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_inventory_definition
    ON inventory_items(item_definition_id);

CREATE INDEX IF NOT EXISTS idx_inventory_player_equipped
    ON inventory_items(player_id, is_equipped);

CREATE INDEX IF NOT EXISTS idx_loadout_player
    ON loadout_slots(player_id, team, slot_type, slot_index);

CREATE INDEX IF NOT EXISTS idx_case_openings_player
    ON case_openings(player_id, opened_at DESC);

CREATE INDEX IF NOT EXISTS idx_tradeups_player
    ON tradeups(player_id, created_at DESC);

-- Keep update timestamps current when records are edited.
CREATE TRIGGER IF NOT EXISTS players_touch_updated_at
AFTER UPDATE ON players
FOR EACH ROW
BEGIN
    UPDATE players
    SET updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
    WHERE id = NEW.id;
END;

CREATE TRIGGER IF NOT EXISTS inventory_items_touch_updated_at
AFTER UPDATE ON inventory_items
FOR EACH ROW
BEGIN
    UPDATE inventory_items
    SET updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
    WHERE id = NEW.id;
END;

CREATE TRIGGER IF NOT EXISTS loadout_slots_touch_updated_at
AFTER UPDATE ON loadout_slots
FOR EACH ROW
BEGIN
    UPDATE loadout_slots
    SET updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
    WHERE id = NEW.id;
END;
