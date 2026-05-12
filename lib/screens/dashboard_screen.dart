import 'package:flutter/material.dart';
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

      // Fetch date_target as well to prevent data loss when editing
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfileScreen(currentUserId: widget.currentUserId))),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false),
          )
        ],
      ),
      body: _memos.isEmpty && !_isLoading
          ? const Center(child: Text("No memos yet. Add one!"))
          : ListView.builder(
        controller: _scrollController,
        itemCount: _memos.length + (_hasMoreMemos ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _memos.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16.0),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final memo = _memos[index];

          return ListTile(
            title: Text(
              memo.contents,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(memo.createdAt ?? ''),
            onTap: () async {
              // Navigate to MemoScreen to read or edit the selected memo
              final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => memo_page.MemoScreen(
                        currentUserId: widget.currentUserId,
                        existingMemo: memo,
                      )
                  )
              );
              // Reload memos if there were any changes
              if (result == true) {
                _loadMemos(reset: true);
              }
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'ai_btn',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(
                  builder: (_) => AiScreen(
                      selectedMemos: [],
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
    );
  }
}
