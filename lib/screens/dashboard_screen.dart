import 'package:flutter/material.dart';
import 'dart:ui'; // Required for ImageFilter
import 'package:shared_preferences/shared_preferences.dart';
import '../models/memo.dart';
import '../database_helper.dart';
import 'memo_screen.dart' as memo_page;
import 'ai_screen.dart';
import 'login_screen.dart';
import 'user_profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  final int currentUserId;
  const DashboardScreen({super.key, required this.currentUserId});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final ScrollController _scrollController = ScrollController();
  static const int _pageSize = 10;
  List<Memo> _memos = [];
  int _currentPage = 0;
  bool _isLoading = false;
  bool _hasMoreMemos = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadMemos(reset: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMemos({bool reset = false}) async {
    if (_isLoading) return;
    if (reset) {
      _currentPage = 0;
      _hasMoreMemos = true;
    }
    if (!_hasMoreMemos) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final db = await DatabaseHelper.instance.database;
      final offset = _currentPage * _pageSize;
      final maps = await db.query(
        'memos',
        where: 'user_id = ?',
        whereArgs: [widget.currentUserId],
        orderBy: 'created_at DESC',
        limit: _pageSize,
        offset: offset,
      );

      final fetched = maps.map((m) => Memo(
        id: m['id'] as int,
        userId: m['user_id'] as int,
        contents: m['contents'] as String,
        dateTarget: m['date_target'] as String?,
        createdAt: m['created_at'] as String?,
      )).toList();

      if (!mounted) return;

      setState(() {
        if (reset) {
          _memos = fetched;
        } else {
          _memos.addAll(fetched);
        }
        _hasMoreMemos = fetched.length == _pageSize;
        _currentPage += 1;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoading || !_hasMoreMemos) return;
    final threshold = 200.0;
    if (_scrollController.position.extentAfter < threshold) {
      _loadMemos();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, Colors.grey.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Dashboard'),
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.person),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfileScreen(currentUserId: widget.currentUserId))),
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                // Clear user session from SharedPreferences on logout
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove('userId');
                await prefs.remove('loginTime');

                if (context.mounted) {
                  Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (route) => false
                  );
                }
              },
            )
          ],
        ),
        body: SafeArea(
          child: _memos.isEmpty && !_isLoading
              ? const Center(child: Text("No memos yet. Add one!", style: TextStyle(color: Colors.black87)))
              : ListView.builder(
            controller: _scrollController,
            itemCount: _memos.length + (_hasMoreMemos ? 1 : 0),
            padding: const EdgeInsets.symmetric(vertical: 10),
            itemBuilder: (context, index) {
              if (index == _memos.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.0),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final memo = _memos[index];

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: ListTile(
                      title: Text(
                        memo.contents,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(memo.createdAt ?? '', style: const TextStyle(color: Colors.black54)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.black54),
                      onTap: () async {
                        final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => memo_page.MemoScreen(
                                  currentUserId: widget.currentUserId,
                                  existingMemo: memo,
                                )
                            )
                        );
                        if (result == true) {
                          _loadMemos(reset: true);
                        }
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        floatingActionButton: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FloatingActionButton(
              heroTag: 'ai_btn',
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(
                    builder: (_) => AiScreen(
                        selectedMemos: const [],
                        currentUserId: widget.currentUserId
                    )
                ));
              },
              child: const Icon(Icons.smart_toy),
            ),
            const SizedBox(height: 10),
            FloatingActionButton(
              heroTag: 'add_btn',
              onPressed: () async {
                final result = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => memo_page.MemoScreen(currentUserId: widget.currentUserId))
                );
                if (result == true) {
                  _loadMemos(reset: true);
                }
              },
              child: const Icon(Icons.add),
            ),
          ],
        ),
      ),
    );
  }
}
