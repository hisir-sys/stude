import 'package:stude_core/stude_core.dart';

/// Placeholder Class 10 content so the app has something to show.
///
/// The chapter names follow the NCERT Class 10 Maths and Science books, but
/// the subtopics, marks and effort values here are rough estimates. The real
/// content comes from the content pipeline (paper trends and curated data).
Roadmap sampleRoadmap() => Roadmap([
      Subject(id: 'math', name: 'Maths', chapters: [
        _ch('m1', 'Real Numbers', 6, 2, [
          "Euclid's division lemma",
          'Fundamental theorem of arithmetic',
          'Irrational numbers',
        ]),
        _ch('m2', 'Polynomials', 5, 2, [
          'Zeroes and graphs',
          'Zeroes and coefficients',
        ]),
        _ch('m3', 'Pair of Linear Equations', 5, 3, [
          'Graphical method',
          'Algebraic methods',
          'Word problems',
        ]),
        _ch('m4', 'Quadratic Equations', 5, 3, [
          'Factorisation',
          'Quadratic formula',
          'Nature of roots',
        ]),
        _ch('m5', 'Arithmetic Progressions', 5, 2, [
          'nth term',
          'Sum of n terms',
        ]),
        _ch('m6', 'Triangles', 7, 4, [
          'Similarity criteria',
          'Basic proportionality theorem',
          'Areas of similar triangles',
        ]),
        _ch('m7', 'Coordinate Geometry', 6, 2, [
          'Distance formula',
          'Section formula',
        ]),
        _ch('m8', 'Introduction to Trigonometry', 7, 3, [
          'Trigonometric ratios',
          'Identities',
          'Standard angles',
        ]),
        _ch('m9', 'Some Applications of Trigonometry', 5, 3, [
          'Heights and distances',
        ]),
        _ch('m10', 'Circles', 6, 3, [
          'Tangent properties',
          'Lengths of tangents',
        ]),
        _ch('m11', 'Areas Related to Circles', 5, 3, [
          'Sectors and segments',
          'Combined figures',
        ]),
        _ch('m12', 'Surface Areas and Volumes', 9, 3, [
          'Combination of solids',
          'Conversion of solids',
          'Frustum of a cone',
        ]),
        _ch('m13', 'Statistics', 6, 3, [
          'Mean',
          'Median',
          'Mode',
        ]),
        _ch('m14', 'Probability', 5, 2, [
          'Classical probability',
          'Problems',
        ]),
      ]),
      Subject(id: 'sci', name: 'Science', chapters: [
        _ch('s1', 'Chemical Reactions and Equations', 5, 2, [
          'Types of reactions',
          'Balancing equations',
        ]),
        _ch('s2', 'Acids, Bases and Salts', 6, 2, [
          'Indicators and pH',
          'Salts and their uses',
        ]),
        _ch('s3', 'Metals and Non-metals', 5, 3, [
          'Reactivity series',
          'Ionic compounds',
        ]),
        _ch('s4', 'Carbon and its Compounds', 6, 4, [
          'Bonding in carbon',
          'Nomenclature',
          'Chemical properties',
        ]),
        _ch('s5', 'Life Processes', 6, 4, [
          'Nutrition and respiration',
          'Transport and excretion',
        ]),
        _ch('s6', 'Control and Coordination', 5, 3, [
          'Nervous system',
          'Hormones in animals and plants',
        ]),
        _ch('s7', 'How do Organisms Reproduce', 5, 3, [
          'Asexual reproduction',
          'Sexual reproduction',
        ]),
        _ch('s8', 'Heredity', 4, 3, [
          "Mendel's experiments",
          'Sex determination',
        ]),
        _ch('s9', 'Light: Reflection and Refraction', 8, 4, [
          'Mirrors',
          'Lenses',
          'Numericals',
        ]),
        _ch('s10', 'The Human Eye and the Colourful World', 4, 2, [
          'Defects of vision',
          'Dispersion and scattering',
        ]),
        _ch('s11', 'Electricity', 7, 4, [
          "Ohm's law",
          'Series and parallel',
          'Heating effect',
        ]),
        _ch('s12', 'Magnetic Effects of Electric Current', 5, 3, [
          'Magnetic field',
          'Motor and generator',
        ]),
        _ch('s13', 'Our Environment', 4, 1, [
          'Food chains',
          'Waste and ozone',
        ]),
      ]),
    ]);

Chapter _ch(
  String id,
  String name,
  double marks,
  int effort,
  List<String> topics,
) =>
    Chapter(
      id: id,
      name: name,
      avgMarks: marks,
      effort: effort,
      topics: [
        for (var i = 0; i < topics.length; i++)
          Topic(id: '$id-${i + 1}', title: topics[i]),
      ],
    );
