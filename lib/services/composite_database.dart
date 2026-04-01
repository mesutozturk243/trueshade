import '../models/composite_material.dart';

class CompositeDatabase {
  static final List<CompositeMaterial> materials = [
    // 3M Filtek Supreme Ultra
    CompositeMaterial(
      id: '1',
      brand: '3M',
      name: 'Filtek Supreme Ultra',
      shade: 'A1',
      lStar: 78.5,
      aStar: -0.5,
      bStar: 15.2,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '2',
      brand: '3M',
      name: 'Filtek Supreme Ultra',
      shade: 'A2',
      lStar: 74.2,
      aStar: 0.8,
      bStar: 17.5,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '3',
      brand: '3M',
      name: 'Filtek Supreme Ultra',
      shade: 'A3',
      lStar: 70.1,
      aStar: 1.5,
      bStar: 19.8,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '4',
      brand: '3M',
      name: 'Filtek Supreme Ultra',
      shade: 'B2',
      lStar: 72.8,
      aStar: -0.2,
      bStar: 16.5,
      type: 'universal',
    ),

    // Ivoclar Tetric N-Ceram
    CompositeMaterial(
      id: '5',
      brand: 'Ivoclar',
      name: 'Tetric N-Ceram',
      shade: 'A1',
      lStar: 79.0,
      aStar: -0.8,
      bStar: 14.8,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '6',
      brand: 'Ivoclar',
      name: 'Tetric N-Ceram',
      shade: 'A2',
      lStar: 75.0,
      aStar: 0.5,
      bStar: 17.0,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '7',
      brand: 'Ivoclar',
      name: 'Tetric N-Ceram',
      shade: 'A3',
      lStar: 71.0,
      aStar: 1.2,
      bStar: 19.2,
      type: 'universal',
    ),

    // Dentsply Ceram.x
    CompositeMaterial(
      id: '8',
      brand: 'Dentsply',
      name: 'Ceram.x Universal',
      shade: 'A1',
      lStar: 78.0,
      aStar: -0.3,
      bStar: 15.5,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '9',
      brand: 'Dentsply',
      name: 'Ceram.x Universal',
      shade: 'A2',
      lStar: 73.5,
      aStar: 1.0,
      bStar: 18.0,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '10',
      brand: 'Dentsply',
      name: 'Ceram.x Universal',
      shade: 'A3',
      lStar: 69.5,
      aStar: 1.8,
      bStar: 20.2,
      type: 'universal',
    ),

    // Kerr Harmonize
    CompositeMaterial(
      id: '11',
      brand: 'Kerr',
      name: 'Harmonize',
      shade: 'A1',
      lStar: 77.8,
      aStar: -0.6,
      bStar: 15.0,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '12',
      brand: 'Kerr',
      name: 'Harmonize',
      shade: 'A2',
      lStar: 73.8,
      aStar: 0.7,
      bStar: 17.8,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '13',
      brand: 'Kerr',
      name: 'Harmonize',
      shade: 'A3',
      lStar: 70.5,
      aStar: 1.4,
      bStar: 19.5,
      type: 'universal',
    ),

    // GC G-aenial
    CompositeMaterial(
      id: '14',
      brand: 'GC',
      name: 'G-aenial',
      shade: 'A1',
      lStar: 78.2,
      aStar: -0.4,
      bStar: 14.5,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '15',
      brand: 'GC',
      name: 'G-aenial',
      shade: 'A2',
      lStar: 74.5,
      aStar: 0.9,
      bStar: 17.2,
      type: 'universal',
    ),
    CompositeMaterial(
      id: '16',
      brand: 'GC',
      name: 'G-aenial',
      shade: 'A3',
      lStar: 70.8,
      aStar: 1.6,
      bStar: 19.8,
      type: 'universal',
    ),
  ];

  static List<CompositeMaterial> findMatches(
    double targetL,
    double targetA,
    double targetB, {
    int maxResults = 5,
  }) {
    final materialsWithDelta = materials.map((material) {
      return {
        'material': material,
        'deltaE': material.deltaE(targetL, targetA, targetB),
      };
    }).toList();

    materialsWithDelta.sort((a, b) {
      return (a['deltaE'] as double).compareTo(b['deltaE'] as double);
    });

    return materialsWithDelta
        .take(maxResults)
        .map((item) => item['material'] as CompositeMaterial)
        .toList();
  }

  static List<String> getBrands() {
    return materials.map((m) => m.brand).toSet().toList()..sort();
  }

  static List<String> getShades() {
    return materials.map((m) => m.shade).toSet().toList()..sort();
  }
}

