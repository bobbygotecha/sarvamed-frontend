/// Medicines the sample store sells (search and detail screens).
class Med {
  const Med(this.name, this.brand, this.maker, this.pack, this.price, {this.rx = true, this.mrp, this.salt = ''});
  final String name;
  final String brand;
  final String maker;
  final String pack;
  final int price;
  final bool rx;
  final int? mrp;
  final String salt;
}

const catalog = [
  Med('Telmisartan 40 mg', 'Telma 40', 'Glenmark', 'Strip of 15 tablets', 142, mrp: 168, salt: 'telmisartan'),
  Med('Telmisartan 80 mg', 'Telma 80', 'Glenmark', 'Strip of 15 tablets', 236, salt: 'telmisartan'),
  Med('Telmisartan + Amlodipine', 'Telma AM', 'Glenmark', 'Strip of 15 tablets', 198, salt: 'telmisartan amlodipine'),
  Med('Metformin 500 mg', 'Glycomet', 'USV', 'Strip of 20 tablets', 38, salt: 'metformin'),
  Med('Atorvastatin 10 mg', 'Atorva', 'Zydus', 'Strip of 15 tablets', 96, salt: 'atorvastatin'),
  Med('Paracetamol 650 mg', 'Dolo 650', 'Micro Labs', 'Strip of 15 tablets', 34, rx: false, salt: 'paracetamol'),
  Med('Paracetamol 500 mg', 'Crocin', 'GSK', 'Strip of 15 tablets', 28, rx: false, salt: 'paracetamol'),
  Med('Pantoprazole 40 mg', 'Pan 40', 'Alkem', 'Strip of 15 tablets', 156, salt: 'pantoprazole'),
  Med('Azithromycin 500 mg', 'Azithral 500', 'Alembic', 'Strip of 3 tablets', 118, salt: 'azithromycin'),
  Med('Calcium + Vitamin D3', 'Shelcal 500', 'Torrent', 'Strip of 15 tablets', 120, rx: false, salt: 'calcium vitamin d3'),
  Med('Cetirizine 10 mg', 'Okacet', 'Cipla', 'Strip of 10 tablets', 22, rx: false, salt: 'cetirizine'),
];
