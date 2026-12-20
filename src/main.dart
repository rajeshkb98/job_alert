import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const JobAlertsApp());

class JobAlertsApp extends StatelessWidget {
  const JobAlertsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Job Alerts',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            colorSchemeSeed: const Color(0xFF1565C0), useMaterial3: true),
        home: const JobsPage(),
      );
}

class Job {
  final String id, title, org, lastDate, link, state, category, vacancies;
  Job(this.id, this.title, this.org, this.lastDate, this.link, this.state,
      this.category, this.vacancies);

  static String _s(Map m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
    }
    return '';
  }

  factory Job.fromMap(Map m, int i) {
    final title = _s(m, ['title', 'post_name', 'post', 'name', 'job_title']);
    final link = _s(m, ['link', 'url', 'source_url', 'apply_link']);
    final id = _s(m, ['id']).isNotEmpty
        ? _s(m, ['id'])
        : (link.isNotEmpty ? link : '$title#$i');
    return Job(
      id,
      title.isEmpty ? 'Untitled notification' : title,
      _s(m, ['department', 'organization', 'org', 'board']),
      _s(m, ['last_date', 'lastDate', 'closing_date', 'end_date']),
      link,
      _s(m, ['state', 'location']),
      _s(m, ['category', 'type', 'qualification']),
      _s(m, ['vacancies', 'posts', 'total_posts']),
    );
  }
}

List<Job> parseJobs(String body) {
  final data = jsonDecode(body);
  List items;
  if (data is List) {
    items = data;
  } else if (data is Map && data['jobs'] is List) {
    items = data['jobs'];
  } else if (data is Map) {
    items = data.values.where((v) => v is Map).toList();
  } else {
    items = [];
  }
  final out = <Job>[];
  for (var i = 0; i < items.length; i++) {
    if (items[i] is Map) out.add(Job.fromMap(items[i] as Map, i));
  }
  return out;
}

const _sample = '''[
 {"title":"Sample: Constable Recruitment 2026","department":"State Police","last_date":"31-01-2027","state":"Madhya Pradesh","category":"Police","vacancies":"1200","link":"https://example.com"},
 {"title":"Sample: Junior Clerk Vacancy","department":"Railway Recruitment Board","last_date":"15-02-2027","state":"All India","category":"Railway","vacancies":"500","link":"https://example.com"}
]''';

class JobsPage extends StatefulWidget {
  const JobsPage({super.key});
  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  List<Job> _jobs = [];
  Set<String> _bookmarks = {}, _seen = {}, _newIds = {};
  String _query = '', _category = 'All', _serverUrl = 'http://192.168.1.2:8000/jobs';
  bool _loading = true, _onlyBookmarks = false;
  String? _status;
  late SharedPreferences _prefs;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    _serverUrl = _prefs.getString('server') ?? _serverUrl;
    _bookmarks = (_prefs.getStringList('bookmarks') ?? []).toSet();
    _seen = (_prefs.getStringList('seen') ?? []).toSet();
    final cache = _prefs.getString('cache');
    if (cache != null) {
      try {
        _jobs = parseJobs(cache);
      } catch (_) {}
    }
    setState(() => _loading = false);
    await _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final r = await http
          .get(Uri.parse(_serverUrl))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('Server returned ${r.statusCode}');
      final body = utf8.decode(r.bodyBytes);
      final jobs = parseJobs(body);
      await _prefs.setString('cache', body);
      final ids = jobs.map((j) => j.id).toSet();
      _newIds = _seen.isEmpty ? {} : ids.difference(_seen);
      _seen = _seen.union(ids);
      await _prefs.setStringList('seen', _seen.toList());
      _jobs = jobs;
      _status = _newIds.isEmpty ? 'Up to date' : '${_newIds.length} new notifications';
    } catch (e) {
      if (_jobs.isEmpty) {
        _jobs = parseJobs(_sample);
        _status = 'Cannot reach server - showing sample data. Check Settings.';
      } else {
        _status = 'Offline - showing saved list';
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  void _toggleBookmark(Job j) {
    setState(() {
      _bookmarks.contains(j.id) ? _bookmarks.remove(j.id) : _bookmarks.add(j.id);
    });
    _prefs.setStringList('bookmarks', _bookmarks.toList());
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _settings() async {
    final c = TextEditingController(text: _serverUrl);
    final res = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Server address'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(
              hintText: 'http://PC-IP:8000/jobs', helperText: 'Phone and PC on same Wi-Fi'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (res != null && res.isNotEmpty) {
      _serverUrl = res;
      await _prefs.setString('server', res);
      _refresh();
    }
  }

  void _details(Job j) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(j.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (j.org.isNotEmpty) Text('Department: ${j.org}'),
          if (j.state.isNotEmpty) Text('State: ${j.state}'),
          if (j.category.isNotEmpty) Text('Category: ${j.category}'),
          if (j.vacancies.isNotEmpty) Text('Vacancies: ${j.vacancies}'),
          if (j.lastDate.isNotEmpty) Text('Last date: ${j.lastDate}'),
          const SizedBox(height: 16),
          if (j.link.isNotEmpty)
            FilledButton.icon(
              onPressed: () => _open(j.link),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open official notification'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = ['All', ..._jobs.map((j) => j.category).where((c) => c.isNotEmpty).toSet()];
    if (!cats.contains(_category)) _category = 'All';
    final q = _query.toLowerCase();
    final shown = _jobs.where((j) {
      if (_onlyBookmarks && !_bookmarks.contains(j.id)) return false;
      if (_category != 'All' && j.category != _category) return false;
      return q.isEmpty ||
          '${j.title} ${j.org} ${j.state} ${j.category}'.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Job Alerts'),
        actions: [
          IconButton(
            tooltip: 'Saved only',
            icon: Icon(_onlyBookmarks ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => setState(() => _onlyBookmarks = !_onlyBookmarks),
          ),
          IconButton(icon: const Icon(Icons.settings), onPressed: _settings),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search jobs, department, state',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: cats
                .map((c) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: _category == c,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                    ))
                .toList(),
          ),
        ),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Align(alignment: Alignment.centerLeft, child: Text(_status!, style: Theme.of(context).textTheme.bodySmall)),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: _loading && _jobs.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                    ? ListView(children: const [SizedBox(height: 120), Center(child: Text('No notifications found'))])
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (_, i) {
                          final j = shown[i];
                          final saved = _bookmarks.contains(j.id);
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            child: ListTile(
                              onTap: () => _details(j),
                              title: Text(j.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              subtitle: Text([
                                if (j.org.isNotEmpty) j.org,
                                if (j.lastDate.isNotEmpty) 'Last date: ${j.lastDate}',
                              ].join('\n')),
                              isThreeLine: j.org.isNotEmpty && j.lastDate.isNotEmpty,
                              leading: _newIds.contains(j.id)
                                  ? const Badge(label: Text('NEW'), child: Icon(Icons.work_outline))
                                  : const Icon(Icons.work_outline),
                              trailing: IconButton(
                                icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                                onPressed: () => _toggleBookmark(j),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ),
      ]),
    );
  }
}
