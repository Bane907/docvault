class DocItem {
  const DocItem({
    required this.id,
    required this.name,
    required this.originalName,
    required this.ext,
    required this.size,
    required this.storagePath,
    required this.uploadedAt,
    required this.modifiedAt,
  });

  final String id, name, originalName, ext, storagePath;
  final int size;
  final DateTime uploadedAt, modifiedAt;

  factory DocItem.fromJson(Map<String, dynamic> m) => DocItem(
        id: m['id'] as String,
        name: m['name'] as String,
        originalName: (m['originalName'] ?? m['name']) as String,
        ext: (m['ext'] ?? '') as String,
        size: (m['size'] ?? 0) as int,
        storagePath: m['storagePath'] as String,
        uploadedAt: DateTime.parse(m['uploadedAt'] as String),
        modifiedAt: DateTime.parse(m['modifiedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'originalName': originalName,
        'ext': ext,
        'size': size,
        'storagePath': storagePath,
        'uploadedAt': uploadedAt.toIso8601String(),
        'modifiedAt': modifiedAt.toIso8601String(),
      };

  DocItem copyWith({String? name, DateTime? modifiedAt}) => DocItem(
        id: id,
        name: name ?? this.name,
        originalName: originalName,
        ext: ext,
        size: size,
        storagePath: storagePath,
        uploadedAt: uploadedAt,
        modifiedAt: modifiedAt ?? this.modifiedAt,
      );
}
