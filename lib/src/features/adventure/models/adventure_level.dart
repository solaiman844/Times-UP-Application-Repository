enum AdventureSeason { spring, day, fall, night, snow }

class AdventureLevel {
  const AdventureLevel({required this.number, required this.season});

  final int number;
  final AdventureSeason season;

  int get chapter => (number - 1) ~/ 10;
  int get tableCeiling => switch (number) {
    <= 5 => 4,
    <= 10 => 6,
    <= 20 => 8,
    _ => 12,
  };

  String get seasonName => switch (season) {
    AdventureSeason.spring => 'Spring',
    AdventureSeason.day => 'Sunny Day',
    AdventureSeason.fall => 'Fall',
    AdventureSeason.night => 'Night',
    AdventureSeason.snow => 'Snow',
  };

  String get backgroundAsset =>
      'assets/images/adventure_ingame_ui/${season.name}_ingame_bg.jpg';
  String get pauseAsset =>
      'assets/images/pause_hud/${season.name}_pause_hud.png';
  String get pauseButtonAsset =>
      'assets/images/pause buttons/${season.name}.png';
  String get timerHudAsset =>
      'assets/images/pause_hud/${season.name}_timer_board_hud.png';

  static AdventureLevel fromNumber(int number) => AdventureLevel(
    number: number,
    season: switch (number) {
      <= 10 => AdventureSeason.day,
      <= 20 => AdventureSeason.fall,
      <= 30 => AdventureSeason.night,
      _ => AdventureSeason.snow,
    },
  );

  static List<AdventureLevel> get all =>
      List.generate(40, (index) => fromNumber(index + 1));
}

class AdventureChapter {
  const AdventureChapter({
    required this.index,
    required this.title,
    required this.mapAsset,
  });

  final int index;
  final String title;
  final String mapAsset;
  int get firstLevel => index * 10 + 1;
  int get lastLevel => firstLevel + 9;

  static const all = [
    AdventureChapter(
      index: 0,
      title: 'DAY',
      mapAsset: 'assets/images/adventure_map/day.jpg',
    ),
    AdventureChapter(
      index: 1,
      title: 'FALL',
      mapAsset: 'assets/images/adventure_map/fall.jpg',
    ),
    AdventureChapter(
      index: 2,
      title: 'NIGHT',
      mapAsset: 'assets/images/adventure_map/night.jpg',
    ),
    AdventureChapter(
      index: 3,
      title: 'SNOW',
      mapAsset: 'assets/images/adventure_map/snow.jpg',
    ),
  ];
}
