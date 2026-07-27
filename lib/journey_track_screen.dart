import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../widgets/common_app_bar.dart';
import 'dashboard_screen.dart';
import 'api/api_routes.dart';
import 'journey_track_start_screen.dart';
import 'journey_track_detail_screen.dart';
import '../widgets/status_badge.dart';
import '../widgets/info_row.dart';
import '../utils/common_utils.dart';

class JourneyTrackScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const JourneyTrackScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<JourneyTrackScreen> createState() => _JourneyTrackScreenState();
}

class _JourneyTrackScreenState extends State<JourneyTrackScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  List<Map<String, dynamic>> _journeys = [];
  List<Map<String, dynamic>> _filteredJourneys = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMoreJourneys = true;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  static const int _pageSize = 15;
  int _currentOffset = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadJourneys();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasMoreJourneys) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= maxScroll - 200) {
      _loadMoreJourneys();
    }
  }

  Future<void> _loadJourneys({bool reset = true}) async {
    if (!mounted) return;
    if (reset) {
      setState(() => _isLoading = true);
      _currentOffset = 0;
      _hasMoreJourneys = true;
    }

    final result = await DbHelper.getJourneyTracks(
      businessId: widget.businessId,
      limit: _pageSize,
      offset: _currentOffset,
    );

    final data = List<Map<String, dynamic>>.from(result['data'] ?? []);

    if (!mounted) return;
    setState(() {
      if (reset) {
        _journeys = data;
        _filteredJourneys = data;
      } else {
        _journeys.addAll(data);
        _filteredJourneys.addAll(data);
      }
      _hasMoreJourneys = data.length >= _pageSize;
      _currentOffset += data.length;
      _isLoading = false;
      _isLoadingMore = false;
    });
  }

  Future<void> _loadMoreJourneys() async {
    if (_isLoadingMore || !_hasMoreJourneys) return;
    setState(() => _isLoadingMore = true);
    await _loadJourneys(reset: false);
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredJourneys = _journeys.where((j) {
        final xtrnnum = (j['xtrnnum'] ?? '').toString().toLowerCase();
        final xh101 = (j['xh101'] ?? '').toString().toLowerCase();
        final xh102 = (j['xh102'] ?? '').toString().toLowerCase();
        final xstr05 = (j['xstr05'] ?? '').toString().toLowerCase();
        return xtrnnum.contains(query) ||
            xh101.contains(query) ||
            xh102.contains(query) ||
            xstr05.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _filteredJourneys = _journeys;
    });
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Journey Track',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadJourneys,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
          ),
        ],
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: titleColor,
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by journey no, time or status...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: _clearFilters,
                        )
                      : null,
                  filled: true,
                  fillColor: surfaceColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => _applyFilters(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredJourneys.length}/${_journeys.length} Journeys',
                    style: const TextStyle(
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredJourneys.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.map_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _journeys.isEmpty ? 'No journey tracks found' : 'No matching journeys',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _filteredJourneys.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _filteredJourneys.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: CircularProgressIndicator(color: primaryColor),
                            ),
                          );
                        }
                        final journey = _filteredJourneys[index];
                        final status = (journey['xstr05'] ?? 'Open').toString();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    journey['xtrnnum']?.toString() ?? 'Unknown',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                                StatusBadge(status: status),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                _buildInfoRow(
                                  'Start Time',
                                  journey['xh101']?.toString().isNotEmpty == true
                                      ? CommonUtils.formatDateTime(journey['xh101'].toString())
                                      : '-',
                                ),
                                const SizedBox(height: 0),
                                _buildInfoRow(
                                  'End Time',
                                  journey['xh102']?.toString().isNotEmpty == true
                                      ? CommonUtils.formatDateTime(journey['xh102'].toString())
                                      : '-',
                                ),
                              ],
                            ),
                            onTap: () {
                              Get.to(
                                () => JourneyTrackDetailScreen(
                                  businessId: widget.businessId,
                                  user: widget.user,
                                  business: widget.business,
                                  journey: journey,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Get.to(
            () => JourneyTrackStartScreen(
              businessId: widget.businessId,
              user: widget.user,
              business: widget.business,
            ),
          );
          _loadJourneys();
        },
        backgroundColor: const Color(0xFF2A9D8F),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return InfoRow(
      padding: const EdgeInsets.symmetric(vertical: 4),
      label: label,
      value: value,
      labelWidth: 90,
      spacing: 3,
      valueFontWeight: FontWeight.w500,
      valueColor: valueColor,
    );
  }
}
