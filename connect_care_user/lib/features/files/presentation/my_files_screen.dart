import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

class MyFilesScreen extends StatefulWidget {
  const MyFilesScreen({super.key});

  @override
  State<MyFilesScreen> createState() => _MyFilesScreenState();
}

class _MyFilesScreenState extends State<MyFilesScreen> {
  final TextEditingController _searchController = TextEditingController();

  static const List<Map<String, String>> demoFiles = [
    {
      'name': 'Welcome Guide.pdf',
      'type': 'PDF Document',
      'size': '1.2 MB',
      'date': '02 Nov 2026',
    },
    {
      'name': 'Support Information.docx',
      'type': 'Word Document',
      'size': '850 KB',
      'date': '01 Nov 2026',
    },
    {
      'name': 'Care Plan.pdf',
      'type': 'PDF Document',
      'size': '2.4 MB',
      'date': '30 Oct 2026',
    },
    {
      'name': 'Profile Photo.jpg',
      'type': 'Image',
      'size': '640 KB',
      'date': '28 Oct 2026',
    },
  ];

  String _searchQuery = '';

  List<Map<String, String>> get filteredFiles {
    return demoFiles.where((file) {
      return file['name']!.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  IconData _fileIcon(String type) {
    if (type == 'Image') return Icons.image_outlined;
    if (type == 'Word Document') {
      return Icons.description_outlined;
    }
    return Icons.picture_as_pdf_outlined;
  }

  void _showFileDetails(BuildContext context, Map<String, String> file) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(file['name']!),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Type: ${file['type']}'),
            const SizedBox(height: 8),
            Text('Size: ${file['size']}'),
            const SizedBox(height: 8),
            Text('Date: ${file['date']}'),
            const SizedBox(height: 16),
            const Text('This is sample demo file information.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final files = filteredFiles;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'File upload will be available after backend integration.',
              ),
            ),
          );
        },
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.upload_file),
        label: const Text('Add File'),
      ),
      appBar: AppBar(title: const Text('My Files')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppTheme.primaryColor.withValues(alpha: 0.08),
            child: const Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    size: 42,
                    color: AppTheme.primaryColor,
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Files',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text('Your shared documents in one place.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value.trim();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search files...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Recent Files',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (files.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 35),
              child: Column(
                children: [
                  Icon(Icons.search_off, size: 45, color: Colors.grey),
                  SizedBox(height: 10),
                  Text('No matching files found.'),
                ],
              ),
            )
          else
            ...files.map((file) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    _fileIcon(file['type']!),
                    color: AppTheme.primaryColor,
                    size: 30,
                  ),
                  title: Text(file['name']!),
                  subtitle: Text('${file['type']} • ${file['size']}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showFileDetails(context, file),
                ),
              );
            }),
          const SizedBox(height: 12),
          const Text(
            'Demo mode: These are sample files, not real uploaded documents.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
