import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/core/constants.dart';
import 'package:infinite_minesweeper/features/game/application/score_provider.dart';

ProviderContainer _c() => ProviderContainer();

void main() {
  group('scoring', () {
    test('empty reveal awards nothing', () {
      final c = _c();
      addTearDown(c.dispose);
      c.read(scoreProvider.notifier).onCellsRevealed([]);
      expect(c.read(scoreProvider).totalScore, 0);
    });

    test('distant, high-risk tiles score more than near, safe tiles', () {
      final near = _c()..read(scoreProvider.notifier);
      final far = _c()..read(scoreProvider.notifier);
      addTearDown(near.dispose);
      addTearDown(far.dispose);

      near.read(scoreProvider.notifier).onCellsRevealed(
        [const RevealedCellInfo(x: 0, y: 0, adjacentMines: 0)],
      );
      far.read(scoreProvider.notifier).onCellsRevealed(
        [const RevealedCellInfo(x: 500, y: 500, adjacentMines: 8)],
      );

      expect(far.read(scoreProvider).totalScore,
          greaterThan(near.read(scoreProvider).totalScore));
    });

    test('double score doubles the points for the same tile', () {
      final single = _c();
      final doubled = _c();
      addTearDown(single.dispose);
      addTearDown(doubled.dispose);

      const tile = RevealedCellInfo(x: 100, y: 0, adjacentMines: 3);
      single.read(scoreProvider.notifier).onCellsRevealed([tile]);
      doubled.read(scoreProvider.notifier).onCellsRevealed([tile], doubleScore: true);

      // Speed multiplier is identical (first reveal in both), so the only
      // difference is the 2x power-up multiplier.
      expect(
        doubled.read(scoreProvider).totalScore,
        closeTo(single.read(scoreProvider).totalScore * 2, 0.001),
      );
    });

    test('flag bonus adds points and reverse undoes them', () {
      final c = _c();
      addTearDown(c.dispose);
      final s = c.read(scoreProvider.notifier);

      s.awardFlagBonus(3);
      expect(c.read(scoreProvider).totalScore, 3 * kFlagBonusPoints);
      expect(c.read(scoreProvider).correctFlags, 3);

      s.reverseFlagBonus();
      expect(c.read(scoreProvider).totalScore, 0);
      expect(c.read(scoreProvider).correctFlags, 0);
    });

    test('flag bonus ignores non-positive counts', () {
      final c = _c();
      addTearDown(c.dispose);
      c.read(scoreProvider.notifier).awardFlagBonus(0);
      expect(c.read(scoreProvider).totalScore, 0);
    });
  });
}
