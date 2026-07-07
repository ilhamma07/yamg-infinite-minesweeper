import 'dart:math';

/// Generates random minesweeper-themed display names for guest accounts.
///
/// Names follow the pattern: `{Adjective} {Noun} {Number}` producing names
/// like "Swift Sweeper 47", "Bold Explorer 812", or "Lucky Digger 3".
class GuestNameGenerator {
  GuestNameGenerator._();

  static final _random = Random();

  static const _adjectives = [
    'Swift',
    'Bold',
    'Lucky',
    'Brave',
    'Keen',
    'Sharp',
    'Sly',
    'Quick',
    'Calm',
    'Fierce',
    'Clever',
    'Daring',
    'Steady',
    'Sneaky',
    'Nimble',
    'Silent',
    'Mighty',
    'Cosmic',
    'Golden',
    'Shadow',
    'Iron',
    'Pixel',
    'Mystic',
    'Turbo',
    'Hyper',
    'Nova',
    'Ember',
    'Frost',
    'Storm',
    'Blaze',
    'Phantom',
    'Stealth',
    'Atomic',
    'Neon',
    'Rogue',
    'Titan',
    'Frosty',
    'Stray',
    'Wily',
    'Brisk',
  ];

  static const _nouns = [
    'Sweeper',
    'Miner',
    'Explorer',
    'Digger',
    'Scout',
    'Seeker',
    'Hunter',
    'Finder',
    'Walker',
    'Runner',
    'Drifter',
    'Ranger',
    'Tapper',
    'Spotter',
    'Dasher',
    'Hopper',
    'Prowler',
    'Tracker',
    'Striker',
    'Glider',
    'Bomber',
    'Defuser',
    'Solver',
    'Mapper',
    'Voyager',
    'Pioneer',
    'Catcher',
    'Charger',
    'Blazer',
    'Rider',
    'Sprinter',
    'Raider',
    'Patcher',
    'Warden',
    'Sentinel',
    'Phantom',
    'Fox',
    'Ace',
    'Wolf',
    'Hawk',
  ];

  /// Returns a random guest name like "Swift Sweeper 47" or "Lucky Digger 203".
  static String generate() {
    final adjective = _adjectives[_random.nextInt(_adjectives.length)];
    final noun = _nouns[_random.nextInt(_nouns.length)];
    final number = _random.nextInt(9999) + 1;
    return '$adjective $noun $number';
  }
}
