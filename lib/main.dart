import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TodoApp());
}

enum TaskPriority {
  low('Low', Color(0xFF10B981)),
  medium('Medium', Color(0xFFF59E0B)),
  high('High', Color(0xFFEF4444));

  const TaskPriority(this.label, this.color);
  final String label;
  final Color color;
}

enum TaskCategory {
  personal('Personal', Icons.person_outline_rounded, Color(0xFF6366F1)),
  work('Work', Icons.work_outline_rounded, Color(0xFF0EA5E9)),
  study('Study', Icons.menu_book_rounded, Color(0xFF8B5CF6)),
  shopping('Shopping', Icons.shopping_bag_outlined, Color(0xFFEC4899)),
  health('Health', Icons.favorite_border_rounded, Color(0xFF10B981));

  const TaskCategory(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

enum TaskFilter {
  all('All'),
  active('Active'),
  completed('Done'),
  highPriority('Priority');

  const TaskFilter(this.label);
  final String label;
}

class TodoItem {
  const TodoItem({
    required this.id,
    required this.title,
    this.notes = '',
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
    this.category = TaskCategory.personal,
    this.dueDate,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String notes;
  final bool isCompleted;
  final TaskPriority priority;
  final TaskCategory category;
  final DateTime? dueDate;
  final DateTime createdAt;

  TodoItem copyWith({
    String? title,
    String? notes,
    bool? isCompleted,
    TaskPriority? priority,
    TaskCategory? category,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) {
    return TodoItem(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'isCompleted': isCompleted,
        'priority': priority.name,
        'category': category.name,
        'dueDate': dueDate?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory TodoItem.fromJson(Map<String, dynamic> json) {
    return TodoItem(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
      priority: TaskPriority.values.firstWhere(
        (p) => p.name == json['priority'],
        orElse: () => TaskPriority.medium,
      ),
      category: TaskCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => TaskCategory.personal,
      ),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'] as String)
          : null,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  bool get isOverdue {
    if (isCompleted || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }
}

class TaskStorage {
  static const MethodChannel _channel =
      MethodChannel('com.antigravity.todo_app/storage');
  static const String _tasksKey = 'tasks_v1';
  static const String _themeKey = 'dark_mode_v1';

  Future<String?> _getString(String key) async {
    try {
      return await _channel.invokeMethod<String>('getString', {'key': key});
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _setString(String key, String value) async {
    try {
      await _channel.invokeMethod<bool>(
        'setString',
        {'key': key, 'value': value},
      );
    } on MissingPluginException {
      // Ignored in tests or unsupported platforms.
    } on PlatformException {
      // Best-effort persistence.
    }
  }

  Future<List<TodoItem>?> loadTasks() async {
    final raw = await _getString(_tasksKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TodoItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTasks(List<TodoItem> tasks) async {
    final raw = jsonEncode(tasks.map((t) => t.toJson()).toList());
    await _setString(_tasksKey, raw);
  }

  Future<bool?> loadDarkMode() async {
    final raw = await _getString(_themeKey);
    if (raw == null) return null;
    return raw == 'true';
  }

  Future<void> saveDarkMode(bool isDark) async {
    await _setString(_themeKey, isDark ? 'true' : 'false');
  }
}

class TodoApp extends StatefulWidget {
  const TodoApp({super.key, this.storage});

  final TaskStorage? storage;

  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  late final TaskStorage _storage = widget.storage ?? TaskStorage();
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final saved = await _storage.loadDarkMode();
    if (saved != null && mounted) {
      setState(() => _isDarkMode = saved);
    }
  }

  void _toggleTheme() {
    setState(() => _isDarkMode = !_isDarkMode);
    _storage.saveDarkMode(_isDarkMode);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    const seed = Color(0xFF4F46E5);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: isDark ? const Color(0xFF171A24) : Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0E1017) : const Color(0xFFF5F6FA),
      appBarTheme: AppBarTheme(
        backgroundColor:
            isDark ? const Color(0xFF0E1017) : const Color(0xFFF5F6FA),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF171A24) : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isDark ? const Color(0xFF252A38) : const Color(0xFFE7E9F2),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1F2330) : const Color(0xFFF2F4F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Tasks',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: TodoHomePage(
        storage: _storage,
        isDarkMode: _isDarkMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class TodoHomePage extends StatefulWidget {
  const TodoHomePage({
    super.key,
    required this.storage,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final TaskStorage storage;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<TodoHomePage> createState() => _TodoHomePageState();
}

class _TodoHomePageState extends State<TodoHomePage> {
  final TextEditingController _searchController = TextEditingController();
  List<TodoItem> _tasks = [];
  TaskFilter _filter = TaskFilter.all;
  bool _isSearching = false;
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initTasks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TodoItem> _defaultStarterTasks() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      TodoItem(
        id: 'starter-1',
        title: 'Welcome to My Tasks',
        notes: 'Tap any task to edit, or swipe left to delete.',
        priority: TaskPriority.high,
        category: TaskCategory.personal,
        dueDate: today,
        createdAt: now,
      ),
      TodoItem(
        id: 'starter-2',
        title: 'Plan today\'s top 3 goals',
        notes: 'Keep things simple and focused.',
        priority: TaskPriority.medium,
        category: TaskCategory.work,
        dueDate: today,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      TodoItem(
        id: 'starter-3',
        title: 'Buy groceries & fresh fruits',
        notes: 'Milk, eggs, bananas, coffee',
        priority: TaskPriority.low,
        category: TaskCategory.shopping,
        dueDate: today.add(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(minutes: 10)),
      ),
      TodoItem(
        id: 'starter-4',
        title: 'Drink 8 glasses of water',
        isCompleted: true,
        priority: TaskPriority.low,
        category: TaskCategory.health,
        dueDate: today,
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
    ];
  }

  Future<void> _initTasks() async {
    final loaded = await widget.storage.loadTasks();
    if (!mounted) return;
    setState(() {
      if (loaded == null) {
        _tasks = _defaultStarterTasks();
        widget.storage.saveTasks(_tasks);
      } else {
        _tasks = loaded;
      }
      _isLoading = false;
    });
  }

  Future<void> _persist() async {
    await widget.storage.saveTasks(_tasks);
  }

  List<TodoItem> get _filteredTasks {
    final query = _searchQuery.trim().toLowerCase();
    final list = _tasks.where((task) {
      final matchesFilter = switch (_filter) {
        TaskFilter.all => true,
        TaskFilter.active => !task.isCompleted,
        TaskFilter.completed => task.isCompleted,
        TaskFilter.highPriority =>
          !task.isCompleted && task.priority == TaskPriority.high,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return task.title.toLowerCase().contains(query) ||
          task.notes.toLowerCase().contains(query) ||
          task.category.label.toLowerCase().contains(query);
    }).toList();

    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      if (a.priority != b.priority) {
        return b.priority.index.compareTo(a.priority.index);
      }
      if (a.dueDate != null && b.dueDate != null) {
        return a.dueDate!.compareTo(b.dueDate!);
      }
      if (a.dueDate != null) return -1;
      if (b.dueDate != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  int get _completedCount => _tasks.where((t) => t.isCompleted).length;

  double get _progress =>
      _tasks.isEmpty ? 0 : _completedCount / _tasks.length;

  void _toggleTask(TodoItem task) {
    setState(() {
      final idx = _tasks.indexWhere((t) => t.id == task.id);
      if (idx != -1) {
        _tasks[idx] = _tasks[idx].copyWith(isCompleted: !task.isCompleted);
      }
    });
    _persist();
  }

  void _deleteTask(TodoItem task) {
    final idx = _tasks.indexWhere((t) => t.id == task.id);
    if (idx == -1) return;
    final removed = _tasks[idx];
    setState(() => _tasks.removeAt(idx));
    _persist();

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text('Deleted "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              setState(() {
                final restoreIdx = idx.clamp(0, _tasks.length);
                _tasks.insert(restoreIdx, removed);
              });
              _persist();
            },
          ),
        ),
      );
  }

  void _clearCompleted() {
    final completed = _tasks.where((t) => t.isCompleted).toList();
    if (completed.isEmpty) return;
    setState(() => _tasks.removeWhere((t) => t.isCompleted));
    _persist();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text(
            'Cleared ${completed.length} completed '
            '${completed.length == 1 ? 'task' : 'tasks'}',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              setState(() => _tasks.addAll(completed));
              _persist();
            },
          ),
        ),
      );
  }

  Future<void> _openTaskSheet({TodoItem? existing}) async {
    final result = await showModalBottomSheet<TodoItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _TaskEditorSheet(existing: existing),
    );
    if (result == null) return;

    setState(() {
      if (existing == null) {
        _tasks.insert(0, result);
      } else {
        final idx = _tasks.indexWhere((t) => t.id == existing.id);
        if (idx != -1) _tasks[idx] = result;
      }
    });
    _persist();
  }

  String _formatToday() {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  int _countForFilter(TaskFilter filter) {
    return switch (filter) {
      TaskFilter.all => _tasks.length,
      TaskFilter.active => _tasks.where((t) => !t.isCompleted).length,
      TaskFilter.completed => _completedCount,
      TaskFilter.highPriority => _tasks
          .where((t) => !t.isCompleted && t.priority == TaskPriority.high)
          .length,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final filtered = _filteredTasks;
    final remaining = _tasks.length - _completedCount;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'Search tasks or categories...',
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Tasks',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  Text(
                    _formatToday(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
        actions: [
          IconButton(
            tooltip: _isSearching ? 'Close search' : 'Search',
            icon: Icon(
              _isSearching ? Icons.close_rounded : Icons.search_rounded,
            ),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
          ),
          IconButton(
            tooltip: widget.isDarkMode ? 'Light mode' : 'Dark mode',
            icon: Icon(
              widget.isDarkMode
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
            onPressed: widget.onToggleTheme,
          ),
          if (_completedCount > 0)
            PopupMenuButton<String>(
              tooltip: 'More options',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                if (value == 'clear_done') _clearCompleted();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'clear_done',
                  child: Row(
                    children: [
                      const Icon(Icons.cleaning_services_outlined, size: 19),
                      const SizedBox(width: 10),
                      Text('Clear completed ($_completedCount)'),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: _SummaryCard(
                    total: _tasks.length,
                    completed: _completedCount,
                    remaining: remaining,
                    progress: _progress,
                    isDark: isDark,
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: TaskFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final f = TaskFilter.values[index];
                      final selected = _filter == f;
                      final count = _countForFilter(f);
                      return ChoiceChip(
                        showCheckmark: false,
                        selected: selected,
                        onSelected: (_) => setState(() => _filter = f),
                        label: Text('${f.label} ($count)'),
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        selectedColor: const Color(0xFF4F46E5),
                        backgroundColor: isDark
                            ? const Color(0xFF171A24)
                            : Colors.white,
                        side: BorderSide(
                          color: selected
                              ? const Color(0xFF4F46E5)
                              : (isDark
                                  ? const Color(0xFF252A38)
                                  : const Color(0xFFE3E6F0)),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: filtered.isEmpty
                      ? _EmptyState(
                          filter: _filter,
                          hasSearch: _searchQuery.trim().isNotEmpty,
                          onAddTap: () => _openTaskSheet(),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final task = filtered[index];
                            return Dismissible(
                              key: ValueKey(task.id),
                              direction: DismissDirection.endToStart,
                              onDismissed: (_) => _deleteTask(task),
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 22),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                              child: _TaskCard(
                                task: task,
                                onToggle: () => _toggleTask(task),
                                onTap: () => _openTaskSheet(existing: task),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openTaskSheet(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New Task',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.total,
    required this.completed,
    required this.remaining,
    required this.progress,
    required this.isDark,
  });

  final int total;
  final int completed;
  final int remaining;
  final double progress;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    final headline = total == 0
        ? 'No tasks yet'
        : remaining == 0
            ? 'All caught up!'
            : '$remaining ${remaining == 1 ? 'task' : 'tasks'} left';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF3730A3), Color(0xFF4F46E5)]
              : const [Color(0xFF4F46E5), Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: isDark ? 0.2 : 0.26),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      total == 0
                          ? 'Tap + New Task to start organizing'
                          : '$completed of $total completed',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$pct%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.22),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Colors.white),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onTap,
  });

  final TodoItem task;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  String _formatDueDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(date.year, date.month, date.day);
    final diff = due.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final overdue = task.isOverdue;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                color: task.isCompleted
                    ? task.priority.color.withValues(alpha: 0.3)
                    : task.priority.color,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 14, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggle,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: task.isCompleted
                                  ? const Color(0xFF4F46E5)
                                  : Colors.transparent,
                              border: Border.all(
                                color: task.isCompleted
                                    ? const Color(0xFF4F46E5)
                                    : theme.colorScheme.outline,
                                width: 2,
                              ),
                            ),
                            child: task.isCompleted
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              task.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                decoration: task.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: task.isCompleted
                                    ? theme.colorScheme.onSurfaceVariant
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            if (task.notes.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                task.notes.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 13,
                                  color: theme.colorScheme.onSurfaceVariant
                                      .withValues(
                                    alpha: task.isCompleted ? 0.65 : 0.9,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _MiniBadge(
                                  icon: task.category.icon,
                                  label: task.category.label,
                                  color: task.category.color,
                                  isDark: isDark,
                                ),
                                _MiniBadge(
                                  label: task.priority.label,
                                  color: task.priority.color,
                                  isDark: isDark,
                                ),
                                if (task.dueDate != null)
                                  _MiniBadge(
                                    icon: Icons.calendar_today_rounded,
                                    label: _formatDueDate(task.dueDate!),
                                    color: overdue
                                        ? const Color(0xFFEF4444)
                                        : (isDark
                                            ? const Color(0xFF94A3B8)
                                            : const Color(0xFF475569)),
                                    isDark: isDark,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    this.icon,
    required this.label,
    required this.color,
    required this.isDark,
  });

  final IconData? icon;
  final String label;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.filter,
    required this.hasSearch,
    required this.onAddTap,
  });

  final TaskFilter filter;
  final bool hasSearch;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, title, subtitle) = hasSearch
        ? (
            Icons.search_off_rounded,
            'No matching tasks',
            'Try searching with a different keyword.',
          )
        : switch (filter) {
            TaskFilter.completed => (
                Icons.task_alt_rounded,
                'No completed tasks yet',
                'Check off a task to see it appear here.',
              ),
            TaskFilter.highPriority => (
                Icons.verified_outlined,
                'No high priority tasks',
                'You\'re clear on urgent items right now.',
              ),
            _ => (
                Icons.checklist_rounded,
                'Your list is empty',
                'Add your first task and stay on top of your day.',
              ),
          };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: const Color(0xFF4F46E5)),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!hasSearch && filter == TaskFilter.all) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAddTap,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add First Task'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TaskEditorSheet extends StatefulWidget {
  const _TaskEditorSheet({this.existing});

  final TodoItem? existing;

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late TaskPriority _priority;
  late TaskCategory _category;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');
    _priority = e?.priority ?? TaskPriority.medium;
    _category = e?.category ?? TaskCategory.personal;
    _dueDate = e?.dueDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final e = widget.existing;
    final item = TodoItem(
      id: e?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: _titleController.text.trim(),
      notes: _notesController.text.trim(),
      isCompleted: e?.isCompleted ?? false,
      priority: _priority,
      category: _category,
      dueDate: _dueDate,
      createdAt: e?.createdAt ?? DateTime.now(),
    );
    Navigator.of(context).pop(item);
  }

  String _dateLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.existing == null ? 'New Task' : 'Edit Task',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      autofocus: widget.existing == null,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Task title',
                        hintText: 'What do you need to do?',
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Please enter a task title';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesController,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        hintText: 'Add details, checklist items, or links...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Priority',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: TaskPriority.values.map((p) {
                        final selected = _priority == p;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: p == TaskPriority.high ? 0 : 8,
                            ),
                            child: ChoiceChip(
                              showCheckmark: false,
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _priority = p),
                              label: Center(child: Text(p.label)),
                              selectedColor: p.color.withValues(alpha: 0.18),
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? p.color
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? p.color
                                    : theme.colorScheme.outlineVariant,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Category',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: TaskCategory.values.map((c) {
                        final selected = _category == c;
                        return ChoiceChip(
                          showCheckmark: false,
                          avatar: Icon(
                            c.icon,
                            size: 16,
                            color: selected ? Colors.white : c.color,
                          ),
                          label: Text(c.label),
                          selected: selected,
                          onSelected: (_) => setState(() => _category = c),
                          selectedColor: c.color,
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Due date',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Today'),
                          onPressed: () => setState(() => _dueDate = today),
                        ),
                        ActionChip(
                          label: const Text('Tomorrow'),
                          onPressed: () => setState(() => _dueDate = tomorrow),
                        ),
                        ActionChip(
                          avatar: const Icon(
                            Icons.calendar_month_rounded,
                            size: 16,
                          ),
                          label: Text(
                            _dueDate == null
                                ? 'Pick date'
                                : _dateLabel(_dueDate!),
                          ),
                          onPressed: _pickDate,
                        ),
                        if (_dueDate != null)
                          ActionChip(
                            avatar: const Icon(Icons.close_rounded, size: 16),
                            label: const Text('Clear'),
                            onPressed: () => setState(() => _dueDate = null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
                child: Text(
                  widget.existing == null ? 'Add Task' : 'Save Changes',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
