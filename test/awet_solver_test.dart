// Awet's step-by-step solver (Four 2.0): every topic, answer and steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:high/high/tutor/awet_solver.dart';

AwetSolution s(String q) {
  final r = AwetSolver.solve(q);
  if (r == null) fail('Awet could not solve: $q');
  return r;
}

void main() {
  group('arithmetic & values', () {
    test('order of operations', () => expect(s('2 + 3 × 4').answer, '14'));
    test('powers and brackets', () => expect(s('(2+3)^2 - 10').answer, '15'));
    test('trig values in degrees', () => expect(s('sin 30 + cos 60').answer, '1'));
    test('square root', () => expect(s('√144 + 2').answer, '14'));
    test('log base 10', () => expect(s('log 1000').answer, '3'));
  });

  group('equations', () {
    test('linear', () => expect(s('solve 2x + 3 = 11').answer, 'x = 4'));
    test('linear with x on both sides', () => expect(s('5x - 2 = 3x + 8').answer, 'x = 5'));
    test('quadratic with two roots', () {
      final r = s('x² - 5x + 6 = 0');
      expect(r.answer, 'x = 2 or x = 3');
      expect(r.steps.join(' '), contains('Discriminant'));
    });
    test('quadratic, repeated root', () => expect(s('x^2 + 6x + 9 = 0').answer, 'x = -3 (repeated)'));
    test('quadratic, no real roots', () => expect(s('x^2 + x + 1 = 0').answer, startsWith('No real roots')));
    test('quadratic with leading coefficient', () => expect(s('2x^2 - 8 = 0').answer, 'x = -2 or x = 2'));
    test('cubic with a rational root', () => expect(s('x^3 - 6x^2 + 11x - 6 = 0').answer, contains('x = 1')));
    test('exponential', () => expect(s('2^x = 32').answer, 'x = 5'));
    test('trig equation sin', () => expect(s('sin x = 0.5').answer, 'x = 30° or x = 150°'));
    test('trig equation cos', () => expect(s('cos x = 0.5').answer, 'x = 60° or x = 300°'));
    test('simultaneous equations', () => expect(s('2x + y = 7, x - y = 2').answer, 'x = 3, y = 1'));
  });

  group('calculus', () {
    test('derivative', () => expect(s('differentiate 3x^3 + 2x^2 - 5x + 1').answer, "f'(x) = 9x² + 4x - 5"));
    test('derivative at a point', () => expect(s('find the derivative of x^2 + 3x at x = 2').answer, "f'(2) = 7"));
    test('indefinite integral', () => expect(s('integrate 3x^2 + 2').answer, 'x³ + 2x + C'));
    test('definite integral', () => expect(s('integral of 2x from 0 to 3').answer, '9'));
  });

  group('statistics & counting', () {
    test('mean, median, mode', () {
      final r = s('find the mean, median and mode of 2, 4, 4, 5, 10');
      expect(r.answer, 'mean = 5, median = 4, mode = 4');
    });
    test('range and standard deviation', () => expect(s('standard deviation of 2, 4, 4, 4, 5, 5, 7, 9').answer, 'σ = 2'));
    test('combination', () => expect(s('5C2').answer, '5C2 = 10'));
    test('permutation', () => expect(s('6P3').answer, '6P3 = 120'));
    test('choose a committee', () => expect(s('in how many ways can you choose 3 students from 10').answer, '10C3 = 120'));
    test('factorial', () => expect(s('5!').answer, '5! = 120'));
    test('probability of a colour', () => expect(s('a bag has 3 red and 5 blue balls. what is the probability of picking a red').answer, startsWith('P = 3/8')));
    test('probability with a die', () => expect(s('probability of getting an even number on a die').answer, 'P = 1/2 = 0.5'));
  });

  group('matrices, vectors, geometry, sequences', () {
    test('2x2 determinant', () => expect(s('det [[1,2],[3,4]]').answer, 'det A = -2'));
    test('3x3 determinant', () => expect(s('determinant of [[2,0,1],[1,3,2],[1,1,1]]').answer, 'det A = 0'));
    test('2x2 inverse', () => expect(s('inverse of [[4,7],[2,6]]').answer, 'A⁻¹ = [[0.6, -0.7], [-0.2, 0.4]]'));
    test('dot product', () => expect(s('dot product of (1,2,3) and (4,5,6)').answer, 'a · b = 32'));
    test('cross product', () => expect(s('cross product of (1,0,0) and (0,1,0)').answer, 'a × b = (0, 0, 1)'));
    test('magnitude', () => expect(s('magnitude of vector (3,4)').answer, '|a| = 5'));
    test('angle between vectors', () => expect(s('angle between vectors (1,0) and (0,1)').answer, 'θ = 90°'));
    test('Pythagoras hypotenuse', () => expect(s('a right angled triangle has sides 6 and 8, find the hypotenuse').answer, 'c = 10'));
    test('Pythagoras missing side', () => expect(s('right triangle with hypotenuse 13 and one side 5').answer, 'b = 12'));
    test('arithmetic sequence term', () => expect(s('arithmetic sequence 3, 7, 11, find the 10th term').answer, 'a10 = 39'));
    test('geometric series sum', () => expect(s('geometric sequence 2, 6, 18, sum of first 5 terms').answer, 'S5 = 242'));
  });

  group('physics', () {
    test('kinematics: final velocity from rest', () {
      final r = s('A car starts from rest and accelerates at 2 m/s² for 5 s. Find its final velocity.');
      expect(r.answer, 'v = 10 m/s');
      expect(r.topic, contains('Kinematics'));
    });
    test('kinematics: distance', () => expect(s('A car starts from rest and accelerates at 2 m/s^2 for 5 s. Find the distance travelled.').answer, 's = 25 m'));
    test('kinematics: deceleration to rest', () {
      final r = s('A bus moving at 20 m/s comes to rest in 4 s. Find the acceleration.');
      expect(r.answer, 'a = -5 m/s²');
      expect(r.steps.join(' '), contains('slowing down'));
    });
    test('kinematics: symbols style', () => expect(s('u = 5, a = 2, t = 3, find v').answer, 'v = 11 m/s'));
    test('free fall height', () => expect(s('A stone is dropped and falls for 2 s. How far does it fall?').answer, 's = 19.6 m'));
    test('average speed', () => expect(s('A runner covers 400 m in 50 s. What is the average speed?').answer, 'speed = 8 m/s'));
    test('force F = ma', () => expect(s('Find the force needed to accelerate a 5 kg mass at 3 m/s^2').answer, 'F = 15 N'));
    test('weight', () => expect(s('What is the weight of a 60 kg student?').answer, 'W = 588 N'));
    test('momentum', () => expect(s('Find the momentum of a 2 kg ball moving at 3 m/s').answer, 'p = 6 kg·m/s'));
    test('kinetic energy', () => expect(s('Calculate the kinetic energy of a 4 kg object moving at 5 m/s').answer, 'KE = 50 J'));
    test('potential energy', () => expect(s('Find the potential energy of a 2 kg book lifted to a height of 10 m').answer, 'PE = 196 J'));
    test('power', () => expect(s('A machine does 600 J of work in 20 s. Find the power.').answer, 'P = 30 W'));
    test("Ohm's law: current", () {
      final r = s('A 12 V battery is connected to a 4 Ω resistor. Find the current.');
      expect(r.answer, 'I = 3 A');
      expect(r.topic, contains('Electricity'));
    });
    test('electric power', () => expect(s('Find the power of a lamp with 240 V and 0.5 A').answer, 'P = 120 W'));
    test('resistance', () => expect(s('Find the resistance when 6 V drives 2 A').answer, 'R = 3 Ω'));
    test('wave speed', () {
      final r = s('A wave has frequency 50 Hz and wavelength 2 m. Find the wave speed.');
      expect(r.answer, 'v = 100 m/s');
      expect(r.topic, contains('Waves'));
    });
    test('wavelength', () => expect(s('Sound travels at 340 m/s with frequency 170 Hz. Find the wavelength.').answer, 'λ = 2 m'));
    test('period', () => expect(s('Find the period of a wave with frequency 4 Hz').answer, 'T = 0.25 s'));
    test('heat Q = mcΔT', () {
      final r = s('How much heat is needed to raise 2 kg of water from 20 °C to 70 °C? c = 4200 J/kg°C');
      expect(r.answer, 'Q = 420000 J');
      expect(r.topic, contains('Thermal'));
    });
    test('density', () => expect(s('Find the density of a block of mass 600 kg and volume 0.2 m^3').answer, 'ρ = 3000 kg/m³'));
    test('two-step chain: KE from rest after acceleration', () => expect(s('A 2 kg trolley starts from rest and accelerates at 3 m/s^2 for 2 s. Find its kinetic energy.').answer, 'KE = 36 J'));
  });

  test('non-calculations are left to the notes search', () {
    expect(AwetSolver.solve('What is photosynthesis?'), isNull);
    expect(AwetSolver.solve('Who was the first emperor of Axum'), isNull);
  });
}
