import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

// ─── Task Model ────────────────────────────────────────────────────────────────

enum Priority { low, medium, high }

class Task {
  String title;
  bool isDone;
  Priority priority;
  DateTime? dueDate;

  Task({
    required this.title,
    this.isDone = false,
    this.priority = Priority.medium,
    this.dueDate,
  });

  // Convert Task to a Map so we can save it
  Map<String, dynamic> toJson() => {
    'title': title,
    'isDone': isDone,
    'priority': priority.index,
    'dueDate': dueDate?.toIso8601String(),
  };

  // Create a Task from saved data
  factory Task.fromJson(Map<String, dynamic> json) => Task(
    title: json['title'],
    isDone: json['isDone'],
    priority: Priority.values[json['priority']],
    dueDate:
    json['dueDate'] != null ? DateTime.parse(json['dueDate']) : null,
  );
}

// ─── App Root (handles dark/light mode) ───────────────────────────────────────

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
      _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'To-Do App',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,

      // Light theme
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.light,
      ),

      // Dark theme
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
      ),

      home: ToDoPage(
        onToggleTheme: _toggleTheme,
        themeMode: _themeMode,
      ),
    );
  }
}

// ─── Main Page ─────────────────────────────────────────────────────────────────

class ToDoPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final ThemeMode themeMode;

  const ToDoPage({
    super.key,
    required this.onToggleTheme,
    required this.themeMode,
  });

  @override
  State<ToDoPage> createState() => _ToDoPageState();
}

class _ToDoPageState extends State<ToDoPage> {
  final TextEditingController _controller = TextEditingController();
  final List<Task> _tasks = [];

  Priority _selectedPriority = Priority.medium;
  DateTime? _selectedDate;

  // ── Persistence ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  @override
  void dispose() {
    _controller.dispose(); // Fix: always dispose controllers!
    super.dispose();
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String? tasksJson = prefs.getString('tasks');
    if (tasksJson != null) {
      final List<dynamic> decoded = jsonDecode(tasksJson);
      setState(() {
        _tasks.addAll(decoded.map((e) => Task.fromJson(e)).toList());
      });
    }
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded =
    jsonEncode(_tasks.map((t) => t.toJson()).toList());
    await prefs.setString('tasks', encoded);
  }

  // ── Add Task ─────────────────────────────────────────────────────────────────

  void _addTask() {
    if (_controller.text.trim().isEmpty) return;

    setState(() {
      _tasks.add(Task(
        title: _controller.text.trim(),
        priority: _selectedPriority,
        dueDate: _selectedDate,
      ));
      _controller.clear();
      _selectedPriority = Priority.medium;
      _selectedDate = null;
    });
    _saveTasks();
  }

  // ── Toggle Done ──────────────────────────────────────────────────────────────

  void _toggleDone(int index) {
    setState(() {
      _tasks[index].isDone = !_tasks[index].isDone;
    });
    _saveTasks();
  }

  // ── Delete Task ──────────────────────────────────────────────────────────────

  void _deleteTask(int index) {
    setState(() {
      _tasks.removeAt(index);
    });
    _saveTasks();
  }

  // ── Pick Date ────────────────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  // ── Priority Helpers ─────────────────────────────────────────────────────────

  Color _priorityColor(Priority p) {
    switch (p) {
      case Priority.high:
        return Colors.red.shade400;
      case Priority.medium:
        return Colors.orange.shade400;
      case Priority.low:
        return Colors.green.shade400;
    }
  }

  String _priorityLabel(Priority p) {
    switch (p) {
      case Priority.high:
        return 'High';
      case Priority.medium:
        return 'Medium';
      case Priority.low:
        return 'Low';
    }
  }

  IconData _priorityIcon(Priority p) {
    switch (p) {
      case Priority.high:
        return Icons.keyboard_double_arrow_up_rounded;
      case Priority.medium:
        return Icons.drag_handle_rounded;
      case Priority.low:
        return Icons.keyboard_double_arrow_down_rounded;
    }
  }

  // ── Due Date Helpers ─────────────────────────────────────────────────────────

  bool _isOverdue(DateTime? date) {
    if (date == null) return false;
    return date.isBefore(DateTime.now().subtract(const Duration(hours: 1)));
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = date.difference(DateTime(now.year, now.month, now.day)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  // ── Show Add Task Bottom Sheet ────────────────────────────────────────────────

  void _showAddTaskSheet() {
    _controller.clear();
    _selectedPriority = Priority.medium;
    _selectedDate = null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),

                const Text(
                  'New Task',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                // Task title input
                TextField(
                  controller: _controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'What needs to be done?',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                  ),
                  onSubmitted: (_) {
                    _addTask();
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 16),

                // Priority selector
                const Text('Priority',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: Priority.values.map((p) {
                    final isSelected = _selectedPriority == p;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setSheetState(() => _selectedPriority = p),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? _priorityColor(p).withOpacity(0.15)
                                : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? _priorityColor(p)
                                  : Colors.grey.shade300,
                              width: isSelected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _priorityIcon(p),
                                color: isSelected
                                    ? _priorityColor(p)
                                    : Colors.grey,
                                size: 20,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _priorityLabel(p),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSelected
                                      ? _priorityColor(p)
                                      : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Due date picker
                const Text('Due Date',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () async {
                    await _pickDate();
                    setSheetState(() {});
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 18),
                        const SizedBox(width: 10),
                        Text(
                          _selectedDate != null
                              ? _formatDate(_selectedDate!)
                              : 'No due date',
                          style: TextStyle(
                            color: _selectedDate != null
                                ? null
                                : Colors.grey,
                          ),
                        ),
                        const Spacer(),
                        if (_selectedDate != null)
                          GestureDetector(
                            onTap: () =>
                                setSheetState(() => _selectedDate = null),
                            child: const Icon(Icons.close,
                                size: 16, color: Colors.grey),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Add button
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      _addTask();
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Add Task',
                        style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final doneTasks = _tasks.where((t) => t.isDone).length;
    final totalTasks = _tasks.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          // Dark/light mode toggle
          IconButton(
            icon: Icon(
              widget.themeMode == ThemeMode.light
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
            ),
            tooltip: 'Toggle theme',
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Progress bar ──────────────────────────────────────────────────
          if (totalTasks > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$doneTasks of $totalTasks done',
                        style: const TextStyle(
                            fontSize: 13, color: Colors.grey),
                      ),
                      Text(
                        '${(doneTasks / totalTasks * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: doneTasks / totalTasks,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                    ),
                  ),
                ],
              ),
            ),

          // ── Task list ─────────────────────────────────────────────────────
          Expanded(
            child: _tasks.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _tasks.length,
              itemBuilder: (context, index) =>
                  _buildTaskCard(index),
            ),
          ),
        ],
      ),

      // ── FAB ───────────────────────────────────────────────────────────────
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddTaskSheet,
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),
    );
  }

  // ── Empty State ───────────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.checklist_rounded,
              size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'No tasks yet!',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade500),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the button below to add your first task.',
            style: TextStyle(color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  // ── Task Card ─────────────────────────────────────────────────────────────────

  Widget _buildTaskCard(int index) {
    final task = _tasks[index];
    final overdue = _isOverdue(task.dueDate) && !task.isDone;

    return Dismissible(
      key: UniqueKey(),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      onDismissed: (_) => _deleteTask(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: task.isDone
              ? Colors.grey.shade100
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            left: BorderSide(
              color: task.isDone
                  ? Colors.grey.shade300
                  : _priorityColor(task.priority),
              width: 4,
            ),
          ),
          boxShadow: task.isDone
              ? []
              : [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ListTile(
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),

          // Checkbox
          leading: GestureDetector(
            onTap: () => _toggleDone(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: task.isDone
                    ? Colors.teal
                    : Colors.transparent,
                border: Border.all(
                  color:
                  task.isDone ? Colors.teal : Colors.grey.shade400,
                  width: 2,
                ),
              ),
              child: task.isDone
                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                  : null,
            ),
          ),

          // Title + date
          title: Text(
            task.title,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 15,
              decoration:
              task.isDone ? TextDecoration.lineThrough : null,
              color: task.isDone ? Colors.grey : null,
            ),
          ),
          subtitle: Row(
            children: [
              // Priority badge
              Container(
                margin: const EdgeInsets.only(top: 4, right: 8),
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _priorityColor(task.priority).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _priorityIcon(task.priority),
                      size: 12,
                      color: _priorityColor(task.priority),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _priorityLabel(task.priority),
                      style: TextStyle(
                        fontSize: 11,
                        color: _priorityColor(task.priority),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // Due date badge
              if (task.dueDate != null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: overdue
                        ? Colors.red.shade50
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        overdue
                            ? Icons.warning_amber_rounded
                            : Icons.calendar_today_outlined,
                        size: 11,
                        color: overdue
                            ? Colors.red.shade400
                            : Colors.blue.shade400,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _formatDate(task.dueDate!),
                        style: TextStyle(
                          fontSize: 11,
                          color: overdue
                              ? Colors.red.shade400
                              : Colors.blue.shade400,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          // Delete button
          trailing: IconButton(
            icon: Icon(Icons.delete_outline,
                color: Colors.grey.shade400, size: 20),
            onPressed: () => _deleteTask(index),
          ),
        ),
      ),
    );
  }
}