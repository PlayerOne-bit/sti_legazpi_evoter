import 'package:flutter/material.dart';
import '../../data/api.dart';
import '../../theme.dart';

class AdminLogPage extends StatefulWidget {
  const AdminLogPage({super.key});

  @override
  State<AdminLogPage> createState() => _AdminLogPageState();
}

class _AdminLogPageState extends State<AdminLogPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final rows = await Api.get('/api/admin/logs?limit=300') as List;
      if (!mounted) return;
      setState(() {
        _items = [for (final row in rows) Map<String, dynamic>.from(row)];
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  String _when(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Unknown time';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}  '
        '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('Recent admin changes',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                tooltip: 'Refresh log',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading && _items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(_error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: C.danger)),
                          ),
                        ],
                      )
                    : _items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                    'Admin changes will appear here as they are made.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: C.muted)),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => Divider(color: C.line),
                            itemBuilder: (context, i) {
                              final row = _items[i];
                              final status = row['statusCode'] as int? ?? 0;
                              final method = row['method']?.toString() ?? '';
                              final path = row['path']?.toString() ?? '';
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      status >= 400 ? C.danger : C.tint,
                                  child: Icon(
                                    status >= 400
                                        ? Icons.error_outline
                                        : Icons.admin_panel_settings_outlined,
                                    color:
                                        status >= 400 ? Colors.white : C.blue,
                                  ),
                                ),
                                title: Text(
                                    '${row['adminUsername']}  ·  $method',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SelectableText(path),
                                      const SizedBox(height: 3),
                                      Text(_when(row['createdAt']),
                                          style: TextStyle(
                                              color: C.muted, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                trailing: Text('$status',
                                    style: TextStyle(
                                        color:
                                            status >= 400 ? C.danger : C.muted,
                                        fontWeight: FontWeight.w700)),
                                isThreeLine: true,
                              );
                            },
                          ),
          ),
        ),
      ],
    );
  }
}
