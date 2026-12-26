import 'package:flutter/material.dart';

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:intl/intl.dart';
import '../models/document_model.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  String _searchQuery = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    DocumentModel.policies,
    DocumentModel.received,
  ];

  List<DocumentModel> _allDocuments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final documents = DocumentModel.listFrom(
        await ApiService.getMyDocuments(),
      );
      if (mounted) setState(() => _allDocuments = documents);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<DocumentModel> get _filteredDocuments {
    return _allDocuments.where((doc) {
      final matchesCategory =
          _selectedCategory == 'All' || doc.category == _selectedCategory;
      final matchesSearch = doc.name.toLowerCase().contains(
        _searchQuery.toLowerCase(),
      );
      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _filteredDocuments;
    return Scaffold(
      appBar: AppBar(title: const Text('Documents')),
      body: Column(
        children: [
          Padding(
            padding: AppSpace.pageTop,
            child: Column(
              children: [
                SearchField(
                  hint: 'Search documents',
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
                Gap.s,
                Segmented<String>(
                  options: {for (final c in _categories) c: c},
                  selected: _selectedCategory,
                  onChanged: (c) => setState(() => _selectedCategory = c),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppListBody(
              onRefresh: _load,
              loading: _loading,
              error: _error,
              empty: shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.folder_open_rounded,
                      title: 'No documents',
                    )
                  : null,
              slivers: [
                AppSliverGroup(
                  count: shown.length,
                  builder: (_, i) => _buildRow(shown[i]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(DocumentModel document) => AppRow(
    leading: IconTile(
      document.category == DocumentModel.policies
          ? Icons.policy_outlined
          : Icons.description_outlined,
    ),
    title: document.name,
    subtitle: _about(document),
    trailing: document.needsAcknowledgement
        ? const Pill('To accept', AppColors.warning)
        : null,
    onTap: () => showAppSheet<void>(
      context,
      (_) => AppSheet(
        title: document.name,
        subtitle: _about(document),
        children: [
          Text(
            document.description.isEmpty
                ? 'Open the web portal to read this document.'
                : document.description,
            style: AppText.body,
          ),
          if (document.needsAcknowledgement) ...[
            Gap.m,
            const InlineNote(
              'Please read and accept it on the web portal.',
              color: AppColors.warning,
            ),
          ],
        ],
      ),
    ),
  );

  static String _about(DocumentModel document) => [
    document.category,
    if (document.date != null) DateFormat('d MMM yyyy').format(document.date!),
  ].join(' · ');
}
