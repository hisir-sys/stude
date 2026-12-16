import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  Set<int> c(String title) => NoticeClassifier.classesFor(title);

  test('single class, roman or digits', () {
    expect(c('Registration for Class XI'), {11});
    expect(c('Class 12 Physics practical'), {12});
    expect(c('Syllabus for class 10th'), {10});
  });

  test('lists and ranges', () {
    expect(c('Date Sheet for Class X and XII Board Examinations 2027'), {10, 12});
    expect(c('Classes X & XII'), {10, 12});
    expect(c('Class IX to XII curriculum'), {9, 10, 11, 12});
    expect(c('Classes 10-12 timetable'), {10, 11, 12});
  });

  test('board names', () {
    expect(c('Senior Secondary examination notice'), {11, 12});
    expect(c('AISSCE 2027 LOC submission'), {12});
    expect(c('Secondary School Examination 2027'), {10});
    expect(c('Secondary curriculum'), {9, 10});
  });

  test('general notices have no class', () {
    expect(c('Holiday notice for CBSE offices'), isEmpty);
    expect(c('Date sheet 2027'), isEmpty);
  });

  test('classes outside 8 to 12 are dropped', () {
    expect(c('Admissions for Class 2'), isEmpty);
    expect(c('Class 6 to 12 third language'), {8, 9, 10, 11, 12});
  });
}
