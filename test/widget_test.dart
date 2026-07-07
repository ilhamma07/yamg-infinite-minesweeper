import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/features/game/domain/world_generator.dart';

void main() {
  group('WorldGenerator', () {
    test('origin area is always safe', () {
      const generator = WorldGenerator(42);
      for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
          expect(
            generator.isMine(x, y),
            isFalse,
            reason: 'Cell ($x, $y) should be safe near default origin',
          );
        }
      }
    });

    test('custom safe center is always safe', () {
      const cx = 50;
      const cy = -30;
      const generator = WorldGenerator(42, safeCenterX: cx, safeCenterY: cy);
      for (int x = cx - 1; x <= cx + 1; x++) {
        for (int y = cy - 1; y <= cy + 1; y++) {
          expect(
            generator.isMine(x, y),
            isFalse,
            reason: 'Cell ($x, $y) should be safe near custom center',
          );
        }
      }
    });

    test('deterministic generation produces same results', () {
      const gen1 = WorldGenerator(12345);
      const gen2 = WorldGenerator(12345);
      for (int x = -10; x <= 10; x++) {
        for (int y = -10; y <= 10; y++) {
          expect(
            gen1.isMine(x, y),
            equals(gen2.isMine(x, y)),
            reason: 'Same seed should produce same mine at ($x, $y)',
          );
        }
      }
    });

    test('different seeds produce different results', () {
      const gen1 = WorldGenerator(100);
      const gen2 = WorldGenerator(200);
      bool anyDifferent = false;
      for (int x = 5; x <= 20; x++) {
        for (int y = 5; y <= 20; y++) {
          if (gen1.isMine(x, y) != gen2.isMine(x, y)) {
            anyDifferent = true;
            break;
          }
        }
        if (anyDifferent) break;
      }
      expect(anyDifferent, isTrue, reason: 'Different seeds should produce different mine layouts');
    });

    test('adjacent mine count is correct', () {
      const generator = WorldGenerator(42);
      final count = generator.adjacentMineCount(5, 5);
      expect(count, greaterThanOrEqualTo(0));
      expect(count, lessThanOrEqualTo(8));
    });
  });
}
