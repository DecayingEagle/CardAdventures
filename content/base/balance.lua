-- All tunable numbers in one place. Most of these are placeholders for the
-- "to be decided" values in docs/DesignDoc.md. Mods can change them too.
return {
  player_hp = 60,
  start_gold = 0,
  hand_size = 8,             -- cards drawn into your hand
  max_cards_per_play = 5,    -- cards you can play at once
  discards_per_battle = 3,
  throw_damage = 5,          -- the opening card throw in a room
  throws_per_room = 1,       -- before the room is cleared
  -- Hitting an enemy with your throw starts the fight with the Upper Hand.
  upper_hand_cards = 2,      -- extra cards in your first hand
  -- If an enemy reaches you first, you're Ambushed: enemies act first.
  poison_turns = 3,

  -- Base damage per rank when a card scores (J/Q/K = 10, A = 11).
  card_values = {
    [2] = 2, [3] = 3, [4] = 4, [5] = 5, [6] = 6, [7] = 7, [8] = 8, [9] = 9,
    [10] = 10, [11] = 10, [12] = 10, [13] = 10, [14] = 11,
  },

  -- Multiplier per poker hand.
  hand_mults = {
    high_card = 1, pair = 1.5, two_pair = 2, three_kind = 2.5, straight = 3,
    flush = 3.5, full_house = 4, four_kind = 5, x_kind = 8,
    straight_flush = 7, royal_flush = 10,
  },

  reward_gold = { 8, 16 },
  reward_choices = 3,
  reward_edition_chance = 0.35,
  secret_gold = { 10, 25 },
  secret_heal = 8,

  -- Floors, keys and the shop.
  floor_rooms = 10,        -- normal rooms per floor (plus start/special rooms)
  start_keys = 1,          -- the treasure room needs one
  room_key_chance = 0.15,  -- chance a cleared room also drops a key
  shop_prices = { passive = 20, active = 18, consumable = 8, key = 7, heal = 6, card_pack = 10 },
  shop_heal = 15,
  boss_gold = 30,
}
