import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/family_document.dart';
import '../widgets/service_scope.dart';
import 'pin_screen.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  bool _unlocked = false;
  bool _loading = true;
  String? _error;
  List<FamilyDocument> _documents = [];
  List<Child> _children = [];

  bool get _canManage =>
      ServiceScope.of(context).roles.can(Permission.manageDocuments);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PinScreen()),
    );
    if (!mounted) return;
    if (ok == true) {
      setState(() => _unlocked = true);
      await _load();
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _load() async {
    try {
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;
      final documents = await locator.documentService.getDocuments();
      final children = await locator.childRepo.getVisibleForFamily(familyId);

      if (!mounted) return;
      setState(() {
        _documents = documents;
        _children = children;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _openDocumentDialog({FamilyDocument? document}) async {
    final result = await showDialog<FamilyDocument>(
      context: context,
      builder: (_) => _DocumentDialog(document: document, children: _children),
    );
    if (result == null || !mounted) return;

    final service = ServiceScope.of(context).documentService;
    if (document == null) {
      await service.addDocument(result);
    } else {
      await service.updateDocument(result.copyWith(id: document.id));
    }
    await _load();
  }

  Future<void> _deleteDocument(FamilyDocument document) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Удалить документ?'),
            content: Text(document.title),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Удалить'),
              ),
            ],
          ),
    );
    if (confirm != true || !mounted) return;
    await ServiceScope.of(context).documentService.deleteDocument(document);
    await _load();
  }

  Future<void> _copyPath(FamilyDocument document) async {
    await Clipboard.setData(ClipboardData(text: document.filePath));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Путь к файлу скопирован')));
  }

  Future<void> _openPreview(FamilyDocument document) async {
    if (document.isImage && File(document.filePath).existsSync()) {
      await showDialog<void>(
        context: context,
        builder:
            (_) => Dialog(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: InteractiveViewer(
                      child: Image.file(
                        File(document.filePath),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  ListTile(
                    title: Text(document.title),
                    subtitle: Text(document.fileName),
                    trailing: IconButton(
                      tooltip: 'Закрыть',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ],
              ),
            ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(document.title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(document.fileName),
                const SizedBox(height: 8),
                Text(
                  document.filePath,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (document.notes?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  Text(document.notes!),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _copyPath(document);
                },
                child: const Text('Скопировать путь'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Готово'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Документы'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          if (_unlocked)
            IconButton(
              tooltip: 'Обновить',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      floatingActionButton:
          _unlocked && _canManage
              ? FloatingActionButton.extended(
                onPressed: () => _openDocumentDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Добавить'),
              )
              : null,
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : !_unlocked
              ? _LockedState(onUnlock: _unlock)
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _DocumentsBanner(),
                    const SizedBox(height: 12),
                    if (_documents.isEmpty)
                      const _EmptyState()
                    else
                      ..._groupedDocuments().entries.expand(
                        (entry) => [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                            child: Text(
                              entry.key,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          ...entry.value.map(_documentCard),
                        ],
                      ),
                    const SizedBox(height: 96),
                  ],
                ),
              ),
    );
  }

  Map<String, List<FamilyDocument>> _groupedDocuments() {
    final map = <String, List<FamilyDocument>>{};
    for (final document in _documents) {
      map.putIfAbsent(document.folderLabel, () => []).add(document);
    }
    return map;
  }

  Widget _documentCard(FamilyDocument document) {
    final color = _colorFor(document.fileType);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => _openPreview(document),
        leading: _DocumentThumb(document: document, color: color),
        title: Text(
          document.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          _subtitleFor(document),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'copy':
                _copyPath(document);
              case 'edit':
                _openDocumentDialog(document: document);
              case 'delete':
                _deleteDocument(document);
            }
          },
          itemBuilder:
              (_) => [
                const PopupMenuItem(
                  value: 'copy',
                  child: Text('Копировать путь'),
                ),
                if (_canManage)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Редактировать'),
                  ),
                if (_canManage)
                  const PopupMenuItem(value: 'delete', child: Text('Удалить')),
              ],
        ),
      ),
    );
  }

  String _subtitleFor(FamilyDocument document) {
    return [
      _typeLabel(document.fileType),
      document.category,
      document.fileName,
      if (document.isProtected) 'PIN',
      if (document.syncStatus != 'synced') 'sync pending',
    ].join(' · ');
  }

  Color _colorFor(DocumentFileType type) {
    switch (type) {
      case DocumentFileType.pdf:
        return Colors.red;
      case DocumentFileType.photo:
      case DocumentFileType.image:
        return Colors.blue;
      case DocumentFileType.other:
        return Colors.blueGrey;
    }
  }

  String _typeLabel(DocumentFileType type) {
    switch (type) {
      case DocumentFileType.pdf:
        return 'PDF';
      case DocumentFileType.photo:
        return 'Фото';
      case DocumentFileType.image:
        return 'Картинка';
      case DocumentFileType.other:
        return 'Файл';
    }
  }
}

class _DocumentThumb extends StatelessWidget {
  final FamilyDocument document;
  final Color color;

  const _DocumentThumb({required this.document, required this.color});

  @override
  Widget build(BuildContext context) {
    final file = File(document.filePath);
    if (document.isImage && file.existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(file, width: 48, height: 48, fit: BoxFit.cover),
      );
    }

    return CircleAvatar(
      backgroundColor: color.withValues(alpha: 0.14),
      child: Icon(_iconFor(document.fileType), color: color),
    );
  }

  IconData _iconFor(DocumentFileType type) {
    switch (type) {
      case DocumentFileType.pdf:
        return Icons.picture_as_pdf;
      case DocumentFileType.photo:
      case DocumentFileType.image:
        return Icons.photo;
      case DocumentFileType.other:
        return Icons.insert_drive_file;
    }
  }
}

class _DocumentDialog extends StatefulWidget {
  final FamilyDocument? document;
  final List<Child> children;

  const _DocumentDialog({this.document, required this.children});

  @override
  State<_DocumentDialog> createState() => _DocumentDialogState();
}

class _DocumentDialogState extends State<_DocumentDialog> {
  static const _pickerChannel = MethodChannel('family_hub/document_picker');

  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _folder;
  late final TextEditingController _fileName;
  late final TextEditingController _notes;
  int? _childId;
  String? _filePath;
  String? _mimeType;
  String? _fileError;
  DocumentFileType _fileType = DocumentFileType.pdf;
  bool _protected = true;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    final document = widget.document;
    _title = TextEditingController(text: document?.title ?? '');
    _category = TextEditingController(text: document?.category ?? 'school');
    _folder = TextEditingController(text: document?.folderName ?? '');
    _fileName = TextEditingController(text: document?.fileName ?? '');
    _notes = TextEditingController(text: document?.notes ?? '');
    _childId = document?.childId;
    _filePath = document?.filePath;
    _mimeType = document?.mimeType;
    _fileType = document?.fileType ?? DocumentFileType.pdf;
    _protected = document?.isProtected ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _folder.dispose();
    _fileName.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() {
      _picking = true;
      _fileError = null;
    });

    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 88,
      );
      if (picked == null) return;

      final stored = await _storePhoto(picked);
      if (!mounted) return;
      setState(() {
        _fileName.text = stored.fileName;
        _filePath = stored.path;
        _mimeType = stored.mimeType;
        _fileType = DocumentFileType.photo;
        if (_title.text.trim().isEmpty) {
          _title.text = _titleFromFileName(stored.fileName);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _fileError = 'Не удалось добавить фото: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickPdf() async {
    setState(() {
      _picking = true;
      _fileError = null;
    });

    try {
      final selected = await _pickerChannel.invokeMapMethod<String, dynamic>(
        'pickPdf',
      );
      if (selected == null) return;
      final fileName = (selected['fileName'] as String?) ?? 'document.pdf';
      final filePath = selected['filePath'] as String?;
      if (filePath == null || filePath.trim().isEmpty) {
        throw StateError('PDF path is empty');
      }

      if (!mounted) return;
      setState(() {
        _fileName.text = fileName;
        _filePath = filePath;
        _mimeType = (selected['mimeType'] as String?) ?? 'application/pdf';
        _fileType = DocumentFileType.pdf;
        if (_title.text.trim().isEmpty) {
          _title.text = _titleFromFileName(fileName);
        }
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _fileError = e.message ?? 'Не удалось выбрать PDF');
    } catch (e) {
      if (!mounted) return;
      setState(() => _fileError = 'Не удалось выбрать PDF: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<_StoredDocumentFile> _storePhoto(XFile picked) async {
    final dir = await getApplicationDocumentsDirectory();
    final documentsDir = Directory(
      '${dir.path}${Platform.pathSeparator}family_documents',
    );
    if (!await documentsDir.exists()) {
      await documentsDir.create(recursive: true);
    }

    final originalName =
        picked.name.trim().isEmpty ? _lastPathPart(picked.path) : picked.name;
    final extension =
        _extensionFromName(originalName).isEmpty
            ? 'jpg'
            : _extensionFromName(originalName);
    final safeName = _safeFileName(originalName);
    final targetName = '${DateTime.now().microsecondsSinceEpoch}_$safeName'
        .replaceAll(RegExp(r'\s+'), '_');
    final normalizedTarget =
        targetName.toLowerCase().endsWith('.$extension')
            ? targetName
            : '$targetName.$extension';
    final target = File(
      '${documentsDir.path}${Platform.pathSeparator}$normalizedTarget',
    );
    final copied = await File(picked.path).copy(target.path);
    return _StoredDocumentFile(
      fileName: originalName,
      path: copied.path,
      mimeType: _imageMime(extension),
    );
  }

  void _save() {
    final title = _title.text.trim();
    final fileName = _fileName.text.trim();
    final filePath = _filePath?.trim() ?? '';
    if (title.isEmpty || fileName.isEmpty || filePath.isEmpty) {
      setState(() {
        _fileError = 'Добавьте фото или PDF и заполните название.';
      });
      return;
    }

    Navigator.pop(
      context,
      FamilyDocument(
        id: widget.document?.id,
        title: title,
        category:
            _category.text.trim().isEmpty ? 'other' : _category.text.trim(),
        childId: _childId,
        memberName: _childName(_childId),
        folderName:
            _folder.text.trim().isEmpty
                ? _childName(_childId)
                : _folder.text.trim(),
        fileName: fileName,
        fileType: _fileType,
        filePath: filePath,
        mimeType: _mimeType,
        notes: _emptyToNull(_notes.text),
        isProtected: _protected,
        syncStatus: widget.document?.syncStatus ?? 'pending',
        familyId: widget.document?.familyId,
        createdAt: widget.document?.createdAt,
      ),
    );
  }

  String? _childName(int? id) {
    if (id == null) return null;
    for (final child in widget.children) {
      if (child.id == id) return child.name;
    }
    return null;
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _lastPathPart(String path) {
    final parts = path.split(RegExp(r'[\\/]'));
    return parts.isEmpty ? path : parts.last;
  }

  String _extensionFromName(String name) {
    final index = name.lastIndexOf('.');
    if (index < 0 || index == name.length - 1) return '';
    return name.substring(index + 1).toLowerCase().replaceAll('/', '');
  }

  String _safeFileName(String name) {
    final cleaned =
        name
            .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
            .replaceAll(RegExp(r'\s+'), '_')
            .trim();
    return cleaned.isEmpty
        ? 'document_${DateTime.now().millisecondsSinceEpoch}.jpg'
        : cleaned;
  }

  String _imageMime(String extension) {
    switch (extension.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  String _titleFromFileName(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final base = dot <= 0 ? fileName : fileName.substring(0, dot);
    return base.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    final selectedFile = _fileName.text.trim();

    return AlertDialog(
      title: Text(widget.document == null ? 'Новый документ' : 'Документ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed:
                      _picking ? null : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Фото'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      _picking ? null : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Галерея'),
                ),
                OutlinedButton.icon(
                  onPressed: _picking ? null : _pickPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('PDF'),
                ),
              ],
            ),
            if (_picking) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_fileError != null) ...[
              const SizedBox(height: 12),
              Text(
                _fileError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (selectedFile.isNotEmpty) ...[
              const SizedBox(height: 12),
              _SelectedFileCard(fileName: selectedFile, fileType: _fileType),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Название'),
            ),
            TextField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: 'Категория',
                hintText: 'school, medical, insurance, certificate',
              ),
            ),
            DropdownButtonFormField<int?>(
              initialValue: _childId,
              decoration: const InputDecoration(labelText: 'Папка'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Общая семейная папка'),
                ),
                ...widget.children.map(
                  (child) => DropdownMenuItem<int?>(
                    value: child.id,
                    child: Text(child.name),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _childId = value),
            ),
            TextField(
              controller: _folder,
              decoration: const InputDecoration(
                labelText: 'Название папки',
                hintText: 'если нужно отдельно',
              ),
            ),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Заметки'),
            ),
            SwitchListTile(
              value: _protected,
              onChanged: (value) => setState(() => _protected = value),
              contentPadding: EdgeInsets.zero,
              title: const Text('Требовать PIN'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _picking ? null : _save,
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}

class _SelectedFileCard extends StatelessWidget {
  final String fileName;
  final DocumentFileType fileType;

  const _SelectedFileCard({required this.fileName, required this.fileType});

  @override
  Widget build(BuildContext context) {
    final isPdf = fileType == DocumentFileType.pdf;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
            color: isPdf ? Colors.red : Colors.blue,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              fileName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoredDocumentFile {
  final String fileName;
  final String path;
  final String mimeType;

  const _StoredDocumentFile({
    required this.fileName,
    required this.path,
    required this.mimeType,
  });
}

class _DocumentsBanner extends StatelessWidget {
  const _DocumentsBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.teal.shade700,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.folder_shared, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Фото и PDF документы хранятся в семейной папке. Доступ защищен PIN, а карточки документов видны здесь после добавления.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LockedState extends StatelessWidget {
  final VoidCallback onUnlock;

  const _LockedState({required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock, size: 52, color: Colors.teal),
            const SizedBox(height: 12),
            const Text(
              'Документы защищены',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Введите PIN, чтобы открыть семейные документы.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onUnlock,
              icon: const Icon(Icons.lock_open),
              label: const Text('Открыть'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'Документов пока нет. Нажмите +, чтобы добавить фото или PDF.',
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 44),
            const SizedBox(height: 12),
            const Text('Не удалось загрузить документы'),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}

extension on FamilyDocument {
  bool get isImage =>
      fileType == DocumentFileType.photo || fileType == DocumentFileType.image;
}
