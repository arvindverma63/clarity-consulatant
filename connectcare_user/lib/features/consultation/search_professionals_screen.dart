import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/models/professional_model.dart';
import '../../core/repositories/professional_repository.dart';
import 'professional_details_screen.dart';

class SearchProfessionalsScreen extends StatefulWidget {
  final String initialCategory;

  const SearchProfessionalsScreen({super.key, this.initialCategory = 'All'});

  @override
  State createState() => _SearchProfessionalsScreenState();
}

class _SearchProfessionalsScreenState extends State<SearchProfessionalsScreen> {
  final TextEditingController _searchController = TextEditingController();
  late String _selectedCategory;
  bool _onlyOnline = false;
  bool _isLoading = true;
  List _results = [];

  final _categories = const ['All', 'Medical', 'Tutor', 'Wellness'];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _loadResults();
  }

  Future _loadResults() async {
    setState(() => _isLoading = true);
    final list = await ProfessionalRepository.fetchProfessionals(
      category: _selectedCategory,
      query: _searchController.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _results = _onlyOnline
          ? list.where((p) => p.isOnline).toList()
          : list;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Find Experts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => _loadResults(),
              decoration: InputDecoration(
                hintText: 'Search by name, specialty or skill...',
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primaryBlue),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () {
                    _searchController.clear();
                    _loadResults();
                  },
                )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final selected = _selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: selected,
                          selectedColor: AppColors.primaryBlue,
                          backgroundColor: AppColors.cardWhite,
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : AppColors.textDark,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) {
                            setState(() => _selectedCategory = cat);
                            _loadResults();
                          },
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Online', style: TextStyle(fontSize: 12)),
                  selected: _onlyOnline,
                  selectedColor: AppColors.successGreen.withValues(alpha: 0.2),
                  checkmarkColor: AppColors.successGreen,
                  onSelected: (val) {
                    setState(() => _onlyOnline = val);
                    _loadResults();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                ? const Center(
              child: Text(
                'No professionals found',
                style: TextStyle(color: AppColors.textGrey),
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: _results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final pro = _results[index] as ProfessionalModel;
                return InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProfessionalDetailsScreen(professional: pro),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.lightBlueBg,
                          child: Text(
                            pro.name.split(' ').last[0],
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pro.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pro.specialty,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textGrey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${pro.experience} • ⭐ ${pro.rating}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}