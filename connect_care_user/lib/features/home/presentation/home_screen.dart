import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/professional.dart';
import '../../../data/repositories/professional_repository.dart';
import '../../../data/repositories/professional_repository_provider.dart';
import '../../appointments/presentation/appointment_booking_screen.dart';
import '../../messages/presentation/messages_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../professionals/presentation/professional_details_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final String phoneNumber;
  final String userEmail;

  const HomeScreen({super.key, this.userName = 'User', this.phoneNumber = '', this.userEmail = ''});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  String _selectedCategory = 'All';
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();

  final ProfessionalRepository _repository =
      ProfessionalRepositoryProvider.create();

  final List<Professional> _professionals = [];

  Timer? _searchDebounce;

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasError = false;
  bool _hasMore = false;

  int _currentPage = 0;
  int _requestId = 0;

  static const int _pageSize = 10;

  final List<Map<String, dynamic>> _categories = [
    {'name': 'Doctors', 'icon': Icons.medical_services_outlined},
    {'name': 'Teachers', 'icon': Icons.school_outlined},
    {'name': 'Therapists', 'icon': Icons.psychology_outlined},
    {'name': 'Counsellors', 'icon': Icons.support_agent_outlined},
    {'name': 'Legal Experts', 'icon': Icons.gavel_outlined},
    {'name': 'Other Experts', 'icon': Icons.work_outline},
  ];

  @override
  void initState() {
    super.initState();
    _loadProfessionals();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProfessionals({bool reset = true}) async {
    if (!reset && (_isLoading || _isLoadingMore || !_hasMore)) {
      return;
    }

    late final int requestId;

    if (reset) {
      requestId = ++_requestId;

      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _hasError = false;
        _hasMore = false;
        _currentPage = 0;
        _professionals.clear();
      });
    } else {
      requestId = _requestId;

      setState(() {
        _isLoadingMore = true;
        _hasError = false;
      });
    }

    final nextPage = reset ? 1 : _currentPage + 1;

    try {
      final result = await _repository.getProfessionals(
        category: _selectedCategory,
        searchQuery: _searchQuery,
        page: nextPage,
        pageSize: _pageSize,
      );

      if (!mounted || requestId != _requestId) return;

      setState(() {
        if (reset) {
          _professionals
            ..clear()
            ..addAll(result.professionals);
        } else {
          _professionals.addAll(result.professionals);
        }

        _currentPage = result.currentPage;
        _hasMore = result.hasMore;

        _isLoading = false;
        _isLoadingMore = false;
        _hasError = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;

      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        _hasError = true;
      });
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });

    _searchDebounce?.cancel();

    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _loadProfessionals();
      }
    });
  }

  void _selectCategory(String category) {
    if (_selectedCategory == category) return;

    setState(() {
      _selectedCategory = category;
    });

    _loadProfessionals();
  }

  void _openFindScreen({String category = 'All'}) {
    _searchDebounce?.cancel();

    setState(() {
      _selectedIndex = 1;
      _selectedCategory = category;
    });

    _loadProfessionals();
  }

  void _goHome() {
    _searchDebounce?.cancel();

    setState(() {
      _selectedIndex = 0;
      _selectedCategory = 'All';
      _searchQuery = '';
      _searchController.clear();
    });

    _loadProfessionals();
  }

  void _clearSearch() {
    _searchDebounce?.cancel();

    _searchController.clear();

    setState(() {
      _searchQuery = '';
    });

    _loadProfessionals();
  }

  void _openProfessionalDetails(Professional professional) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ProfessionalDetailsScreen(professionalId: professional.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _goHome();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'ConnectCare',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const NotificationsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.notifications_none),
            ),
          ],
        ),
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            _buildHomeContent(),
            _buildFindContent(),
            const MessagesScreen(),
            ProfileScreen(
              userName: widget.userName,
              phoneNumber: widget.phoneNumber,
              email: widget.userEmail,
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() {
              _selectedIndex = index;
            });
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.search),
              selectedIcon: Icon(Icons.manage_search),
              label: 'Find',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat),
              label: 'Messages',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeContent() {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => _loadProfessionals(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, ${widget.userName}!',
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF173D3A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'How can we help you today?',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
              ),
              const SizedBox(height: 22),

              _buildSearchBar(),

              const SizedBox(height: 28),

              _sectionHeading('Explore Categories'),

              const SizedBox(height: 14),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _categories.length,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.95,
                ),
                itemBuilder: (context, index) {
                  final category = _categories[index];

                  return _buildCategoryCard(
                    category['name'] as String,
                    category['icon'] as IconData,
                  );
                },
              ),

              const SizedBox(height: 28),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _sectionHeading('Recommended Professionals'),
                  TextButton(
                    onPressed: () => _openFindScreen(),
                    child: const Text('View All'),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              if (_isLoading && _professionals.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(25),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_hasError && _professionals.isEmpty)
                _buildErrorState()
              else if (_professionals.isEmpty)
                _buildEmptyState()
              else
                ..._professionals
                    .take(3)
                    .map(
                      (professional) => _buildProfessionalCard(professional),
                    ),

              const SizedBox(height: 20),

              Center(
                child: Text(
                  'ConnectCare • Care. Connect. Grow.',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFindContent() {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('Find Professionals'),
                const SizedBox(height: 8),
                Text(
                  'Search and connect with the right expert.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                _buildSearchBar(),
              ],
            ),
          ),

          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _categoryFilterChip('All'),
                ..._categories.map(
                  (category) => _categoryFilterChip(category['name'] as String),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '${_professionals.length} professionals loaded',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          const SizedBox(height: 8),

          Expanded(
            child: _isLoading && _professionals.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _hasError && _professionals.isEmpty
                ? _buildErrorState()
                : _professionals.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount:
                        _professionals.length + (_hasMore || _hasError ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _professionals.length) {
                        if (_hasError) {
                          return TextButton.icon(
                            onPressed: () => _loadProfessionals(reset: false),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry loading more'),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: _isLoadingMore
                                ? const CircularProgressIndicator()
                                : OutlinedButton(
                                    onPressed: () =>
                                        _loadProfessionals(reset: false),
                                    child: const Text('Load More'),
                                  ),
                          ),
                        );
                      }

                      return _buildProfessionalCard(_professionals[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      onChanged: _onSearchChanged,
      decoration: InputDecoration(
        hintText: 'Search doctor, teacher, therapist...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close))
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppTheme.primaryColor),
        ),
      ),
    );
  }

  Widget _sectionHeading(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: Color(0xFF173D3A),
      ),
    );
  }

  Widget _buildCategoryCard(String name, IconData icon) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openFindScreen(category: name),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppTheme.primaryColor, size: 30),
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryFilterChip(String category) {
    final selected = _selectedCategory == category;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(category),
        selected: selected,
        onSelected: (_) => _selectCategory(category),
        selectedColor: AppTheme.primaryColor.withValues(alpha: 0.15),
        labelStyle: TextStyle(
          color: selected ? AppTheme.primaryColor : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildProfessionalCard(Professional professional) {
    final isDemo = ProfessionalRepositoryProvider.useDemoData;

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: AppTheme.primaryColor.withValues(
                    alpha: 0.12,
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    size: 30,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        professional.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        professional.speciality,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      if (professional.experienceYears > 0) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${professional.experienceYears} years experience',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _statusChip(
                            professional.isVerified ? 'Verified' : 'Not verified',
                            professional.isVerified,
                          ),
                          _statusChip(
                            professional.isAvailable ? 'Available' : 'Unavailable',
                            professional.isAvailable,
                          ),
                        ],
                      ),
                      if (isDemo) ...[
                        const SizedBox(height: 5),
                        Text(
                          'Demo profile',
                          style: TextStyle(
                            color: Colors.orange.shade800,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (professional.rating != null)
                  Column(
                    children: [
                      const Icon(Icons.star, color: Colors.amber, size: 18),
                      Text(
                        professional.rating!.toStringAsFixed(1),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (isDemo)
                        const Text(
                          'Demo rating',
                          style: TextStyle(fontSize: 9),
                        ),
                    ],
                  ),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openProfessionalDetails(professional),
                    child: const Text('View Profile'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: professional.isAvailable
                        ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AppointmentBookingScreen(
                                  professional: professional,
                                ),
                              ),
                            );
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                    ),
                    child: const Text('Book Session'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String label, bool positive) {
    final color = positive ? AppTheme.primaryColor : Colors.grey.shade700;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 42, color: Colors.grey),
            const SizedBox(height: 12),
            const Text(
              'Unable to load professionals.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _loadProfessionals(),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 42, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No professionals found.', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Try another search or category.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}
