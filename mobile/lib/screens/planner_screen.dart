import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  List<dynamic> _sessions = [];
  List<dynamic> _subjects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Api.get('/api/planner');
      final b = await Api.get('/api/subjects');
      if (a.statusCode == 200 && b.statusCode == 200 && mounted) {
        setState(() {
          _sessions = jsonDecode(a.body);
          _subjects = jsonDecode(b.body);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _showAddDialog() {
    final titleCtrl = TextEditingController();
    int? selectedSubjectId = _subjects.isNotEmpty ? _subjects.first['id'] : null;
    DateTime selectedDate = DateTime.now().add(const Duration(hours: 1));
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(selectedDate);
    int minutes = 30;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Planifier une séance',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Titre ou objectif',
                  hintText: 'Ex: Révision Chapitre 2',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (_subjects.isNotEmpty)
                DropdownButtonFormField<int>(
                  initialValue: selectedSubjectId,
                  decoration: const InputDecoration(
                    labelText: 'Matière',
                    border: OutlineInputBorder(),
                  ),
                  items: _subjects.map<DropdownMenuItem<int>>((s) {
                    return DropdownMenuItem<int>(
                      value: s['id'],
                      child: Text(s['name']),
                    );
                  }).toList(),
                  onChanged: (v) => setModalState(() => selectedSubjectId = v),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text('${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 90)),
                        );
                        if (d != null) {
                          setModalState(() {
                            selectedDate = DateTime(d.year, d.month, d.day,
                                selectedTime.hour, selectedTime.minute);
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(selectedTime.format(context)),
                      onPressed: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: selectedTime,
                        );
                        if (t != null) {
                          setModalState(() {
                            selectedTime = t;
                            selectedDate = DateTime(selectedDate.year, selectedDate.month,
                                selectedDate.day, t.hour, t.minute);
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Durée cible : '),
                  ChoiceChip(
                    label: const Text('25 min'),
                    selected: minutes == 25,
                    onSelected: (_) => setModalState(() => minutes = 25),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('45 min'),
                    selected: minutes == 45,
                    onSelected: (_) => setModalState(() => minutes = 45),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('60 min'),
                    selected: minutes == 60,
                    onSelected: (_) => setModalState(() => minutes = 60),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final t = titleCtrl.text.trim();
                  if (t.isEmpty) return;
                  Navigator.pop(ctx);
                  await Api.post('/api/planner', {
                    'title': t,
                    'subjectId': selectedSubjectId,
                    'scheduledFor': selectedDate.toIso8601String(),
                    'targetMinutes': minutes,
                  });
                  _load();
                },
                child: const Text('Enregistrer la séance'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(int id) async {
    await Api.delete('/api/planner/$id');
    _load();
  }

  Future<void> _toggleDone(int id, bool isDone) async {
    await Api.post('/api/planner/$id/status?status=${isDone ? 1 : 0}');
    _load();
  }

  String _formatDate(String iso) {
    final d = DateTime.parse(iso).toLocal();
    final now = DateTime.now();
    final time = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return "Aujourd'hui à $time";
    }
    if (d.year == now.year && d.month == now.month && d.day == now.day + 1) {
      return "Demain à $time";
    }
    return '${d.day}/${d.month} à $time';
  }

  @override
  Widget build(BuildContext context) {
    final pending = _sessions.where((s) => s['status'] == 0).toList();
    final completed = _sessions.where((s) => s['status'] == 1).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Planificateur d\'étude')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Planifier'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _sessions.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.event_available, size: 64, color: Colors.grey),
                      const SizedBox(height: 12),
                      const Text('Aucune séance planifiée.'),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _showAddDialog,
                        child: const Text('Planifier ta première séance'),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (pending.isNotEmpty) ...[
                      const Text('À venir',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...pending.map((s) => _buildCard(s)),
                      const SizedBox(height: 16),
                    ],
                    if (completed.isNotEmpty) ...[
                      const Text('Terminées',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 8),
                      ...completed.map((s) => _buildCard(s)),
                    ],
                  ],
                ),
    );
  }

  Widget _buildCard(Map s) {
    final isDone = s['status'] == 1;
    final subject = s['subjectName'] ?? 'Sans matière';

    return Card(
      child: ListTile(
        leading: Checkbox(
          value: isDone,
          onChanged: (v) => _toggleDone(s['id'], v ?? false),
        ),
        title: Text(
          s['title'],
          style: TextStyle(
            decoration: isDone ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text('$subject • ${s['targetMinutes']} min • ${_formatDate(s['scheduledFor'])}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () => _delete(s['id']),
        ),
      ),
    );
  }
}