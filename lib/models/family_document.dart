enum DocumentFileType { pdf, photo, image, other }

class FamilyDocument {
  final int? id;
  final String title;
  final String category;
  final int? childId;
  final String? memberName;
  final String? folderName;
  final String fileName;
  final DocumentFileType fileType;
  final String filePath;
  final String? mimeType;
  final String? notes;
  final bool isProtected;
  final String syncStatus;
  final int? familyId;
  final DateTime createdAt;
  final DateTime updatedAt;

  FamilyDocument({
    this.id,
    required this.title,
    this.category = 'other',
    this.childId,
    this.memberName,
    this.folderName,
    required this.fileName,
    this.fileType = DocumentFileType.other,
    required this.filePath,
    this.mimeType,
    this.notes,
    this.isProtected = true,
    this.syncStatus = 'pending',
    this.familyId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  String get folderLabel {
    if (folderName?.trim().isNotEmpty == true) return folderName!.trim();
    if (memberName?.trim().isNotEmpty == true) return memberName!.trim();
    return 'Family';
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'category': category,
    'child_id': childId,
    'member_name': memberName,
    'folder_name': folderName,
    'file_name': fileName,
    'file_type': fileType.name,
    'file_path': filePath,
    'mime_type': mimeType,
    'notes': notes,
    'protected': isProtected ? 1 : 0,
    'sync_status': syncStatus,
    'family_id': familyId,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  factory FamilyDocument.fromMap(Map<String, dynamic> map) => FamilyDocument(
    id: map['id'] as int?,
    title: map['title'] as String,
    category: (map['category'] as String?) ?? 'other',
    childId: map['child_id'] as int?,
    memberName: map['member_name'] as String?,
    folderName: map['folder_name'] as String?,
    fileName: map['file_name'] as String,
    fileType: DocumentFileType.values.firstWhere(
      (type) => type.name == (map['file_type'] as String?),
      orElse: () => DocumentFileType.other,
    ),
    filePath: map['file_path'] as String,
    mimeType: map['mime_type'] as String?,
    notes: map['notes'] as String?,
    isProtected: ((map['protected'] as num?)?.toInt() ?? 1) == 1,
    syncStatus: (map['sync_status'] as String?) ?? 'pending',
    familyId: map['family_id'] as int?,
    createdAt: DateTime.parse(map['created_at'] as String),
    updatedAt: DateTime.parse(map['updated_at'] as String),
  );

  FamilyDocument copyWith({
    int? id,
    String? title,
    String? category,
    int? childId,
    String? memberName,
    String? folderName,
    String? fileName,
    DocumentFileType? fileType,
    String? filePath,
    String? mimeType,
    String? notes,
    bool? isProtected,
    String? syncStatus,
    int? familyId,
    DateTime? updatedAt,
  }) => FamilyDocument(
    id: id ?? this.id,
    title: title ?? this.title,
    category: category ?? this.category,
    childId: childId ?? this.childId,
    memberName: memberName ?? this.memberName,
    folderName: folderName ?? this.folderName,
    fileName: fileName ?? this.fileName,
    fileType: fileType ?? this.fileType,
    filePath: filePath ?? this.filePath,
    mimeType: mimeType ?? this.mimeType,
    notes: notes ?? this.notes,
    isProtected: isProtected ?? this.isProtected,
    syncStatus: syncStatus ?? this.syncStatus,
    familyId: familyId ?? this.familyId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
