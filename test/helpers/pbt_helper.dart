import 'dart:math';

/// A lightweight property-based testing helper for Dart.
///
/// Runs a property assertion [numRuns] times with randomly generated inputs.
/// If the property fails, it reports the failing input.
class PropertyTest {
  static final Random _random = Random(42); // Fixed seed for reproducibility

  /// Runs a property test [numRuns] times.
  /// [generator] produces a random input of type [T].
  /// [property] is the assertion that must hold for all generated inputs.
  /// Throws [AssertionError] with the failing input if the property fails.
  static void forAll<T>({
    required T Function(Random random) generator,
    required void Function(T input) property,
    int numRuns = 100,
    String? description,
  }) {
    for (int i = 0; i < numRuns; i++) {
      final input = generator(_random);
      try {
        property(input);
      } catch (e) {
        throw AssertionError(
          'Property${description != null ? " ($description)" : ""} failed on '
          'run ${i + 1}/$numRuns with input: $input\n'
          'Original error: $e',
        );
      }
    }
  }

  /// Runs a property test with two generated inputs.
  static void forAll2<A, B>({
    required A Function(Random random) generatorA,
    required B Function(Random random) generatorB,
    required void Function(A a, B b) property,
    int numRuns = 100,
    String? description,
  }) {
    for (int i = 0; i < numRuns; i++) {
      final a = generatorA(_random);
      final b = generatorB(_random);
      try {
        property(a, b);
      } catch (e) {
        throw AssertionError(
          'Property${description != null ? " ($description)" : ""} failed on '
          'run ${i + 1}/$numRuns with inputs: ($a, $b)\n'
          'Original error: $e',
        );
      }
    }
  }

  /// Runs a property test with three generated inputs.
  static void forAll3<A, B, C>({
    required A Function(Random random) generatorA,
    required B Function(Random random) generatorB,
    required C Function(Random random) generatorC,
    required void Function(A a, B b, C c) property,
    int numRuns = 100,
    String? description,
  }) {
    for (int i = 0; i < numRuns; i++) {
      final a = generatorA(_random);
      final b = generatorB(_random);
      final c = generatorC(_random);
      try {
        property(a, b, c);
      } catch (e) {
        throw AssertionError(
          'Property${description != null ? " ($description)" : ""} failed on '
          'run ${i + 1}/$numRuns with inputs: ($a, $b, $c)\n'
          'Original error: $e',
        );
      }
    }
  }

  // -------------------------------------------------------------------------
  // Common generators
  // -------------------------------------------------------------------------

  /// Generates a random double in [min, max].
  static double Function(Random) doubleInRange(double min, double max) {
    return (Random r) => min + r.nextDouble() * (max - min);
  }

  /// Generates a random positive double in (0, max].
  static double Function(Random) positiveDouble({double max = 9999999.99}) {
    return (Random r) => 0.01 + r.nextDouble() * (max - 0.01);
  }

  /// Generates a random string of length [minLen] to [maxLen].
  static String Function(Random) randomString({
    int minLen = 0,
    int maxLen = 100,
  }) {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ';
    return (Random r) {
      final len = minLen + r.nextInt(maxLen - minLen + 1);
      return String.fromCharCodes(
        List.generate(len, (_) => chars.codeUnitAt(r.nextInt(chars.length))),
      );
    };
  }

  /// Generates a random integer in [min, max].
  static int Function(Random) intInRange(int min, int max) {
    return (Random r) => min + r.nextInt(max - min + 1);
  }

  /// Picks a random element from a list.
  static T Function(Random) oneOf<T>(List<T> values) {
    return (Random r) => values[r.nextInt(values.length)];
  }

  /// Generates a random boolean.
  static bool Function(Random) boolean() {
    return (Random r) => r.nextBool();
  }
}
