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
  List<Memo> _memos = [];
  List<Memo> _selectedMemos = [];

  @override
  void initState() {
    super.initState();
    _loadMemos();
  }

  Future<void> _loadMemos() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('memos', where: 'user_id = ?', whereArgs: [widget.currentUserId]);

    setState(() {
      _memos = maps.map((m) => Memo(
        id: m['id'] as int,
        userId: m['user_id'] as int,
        contents: m['contents'] as String,
        createdAt: m['created_at'] as String?,
      )).toList();
    });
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
      body: _memos.isEmpty
          ? const Center(child: Text("No memos yet. Add one!"))
          : ListView.builder(
        itemCount: _memos.length,
        itemBuilder: (context, index) {
          final memo = _memos[index];
          final isSelected = _selectedMemos.any((m) => m.id == memo.id);

          return CheckboxListTile(
            title: Text(memo.contents),
            subtitle: Text(memo.createdAt ?? ''),
            value: isSelected,
            onChanged: (bool? value) {
              setState(() {
                if (value == true) {
                  _selectedMemos.add(memo);
                } else {
                  _selectedMemos.removeWhere((m) => m.id == memo.id);
                }
              });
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
                      selectedMemos: _selectedMemos,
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
                _loadMemos();
              }
            },
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
