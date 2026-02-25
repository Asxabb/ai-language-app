// ...existing code...
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // initialize Supabase (fill your values)
  await Supabase.initialize(
    url: 'SUPABASE_URL', // <-- замените
    anonKey: 'SUPABASE_ANON_KEY', // <-- замените
  );
  runApp(MyApp());
}

final supabase = Supabase.instance.client;

// ...existing code...
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LangPlay',
      theme: ThemeData(primarySwatch: Colors.green),
      home: AuthGate(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// ...existing code...
class AuthGate extends StatefulWidget {
  @override
  _AuthGateState createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Session? _session;
  @override
  void initState() {
    super.initState();
    _session = supabase.auth.currentSession;
    supabase.auth.onAuthStateChange.listen((data) {
      final sess = data.session;
      setState(() => _session = sess);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_session == null) return AuthPage();
    return HomePage();
  }
}

// ...existing code...
class AuthPage extends StatefulWidget {
  @override
  _AuthPageState createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _isLogin = true;
  bool _loading = false;
  String? _lang = 'English';

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      if (_isLogin) {
        await supabase.auth.signInWithPassword(
          email: _email.text,
          password: _pass.text,
        );
      } else {
        final res = await supabase.auth.signUp(
          email: _email.text,
          password: _pass.text,
        );
        final user = res.user;
        if (user != null) {
          await supabase.from('profiles').insert({
            'id': user.id,
            'email': _email.text,
            'name': _name.text,
            'level': 'A1',
            'xp': 0,
            'streak': 0,
            'language': _lang,
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LangPlay — Вход / Регистрация')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (!_isLogin)
              TextField(controller: _name, decoration: InputDecoration(labelText: 'Имя')),
            TextField(controller: _email, decoration: InputDecoration(labelText: 'Email')),
            TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: 'Пароль')),
            DropdownButton<String>(
              value: _lang,
              items: ['English', 'Español', 'Deutsch', 'Français']
                  .map((l) => DropdownMenuItem(child: Text(l), value: l))
                  .toList(),
              onChanged: (v) => setState(() => _lang = v),
            ),
            SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: Text(_isLogin ? 'Войти' : 'Зарегистрироваться'),
            ),
            TextButton(
              onPressed: () => setState(() => _isLogin = !_isLogin),
              child: Text(_isLogin ? 'Нет аккаунта? Зарегистрироваться' : 'Уже есть аккаунт? Войти'),
            ),
          ],
        ),
      ),
    );
  }
}

// ...existing code...
class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? profile;
  bool loading = true;

  Future<void> loadProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    final res = await supabase.from('profiles').select().eq('id', user.id).single().maybeSingle();
    setState(() {
      profile = res as Map<String, dynamic>?;
      loading = false;
    });
  }

  Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  @override
  void initState() {
    super.initState();
    loadProfile();
    // removed the realtime subscription line that referenced an undefined symbol
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Scaffold(body: Center(child: CircularProgressIndicator()));
    final level = profile?['level'] ?? 'A1';
    final xp = profile?['xp'] ?? 0;
    final streak = profile?['streak'] ?? 0;
    final lang = profile?['language'] ?? 'English';
    final progress = (xp is int ? (xp % 100) / 100 : 0.0);

    return Scaffold(
      appBar: AppBar(
        title: Text('Главная — $lang'),
        actions: [
          IconButton(icon: Icon(Icons.person), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(profile: profile!)))),
          IconButton(icon: Icon(Icons.logout), onPressed: signOut),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text('Уровень: $level', style: TextStyle(fontSize: 20)),
            SizedBox(height: 6),
            LinearProgressIndicator(value: progress),
            SizedBox(height: 6),
            Text('XP: $xp   Streak: $streak'),
            SizedBox(height: 16),
            ElevatedButton.icon(
              icon: Icon(Icons.play_arrow),
              label: Text('Начать урок'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonListPage(lang: lang))),
            ),
            ElevatedButton.icon(
              icon: Icon(Icons.quiz),
              label: Text('Тест определения уровня'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlacementTestPage())),
            ),
            ElevatedButton.icon(
              icon: Icon(Icons.videocam),
              label: Text('Повторить уроки'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonListPage(lang: lang))),
            ),
            SizedBox(height: 12),
            MiniGameCard(onEarnXP: (gained) => _addXp(gained)),
          ],
        ),
      ),
    );
  }

  Future<void> _addXp(int amount) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    // removed invalid .rpc usage; use read-modify-update fallback
    final cur = (await supabase.from('profiles').select('xp,streak').eq('id', user.id).single()) as Map;
    final newXp = (cur['xp'] as int) + amount;
    final newStreak = (cur['streak'] as int) + 1;
    await supabase.from('profiles').update({'xp': newXp, 'streak': newStreak}).eq('id', user.id);
    await loadProfile();
  }
}

// ...existing code...
class ProfilePage extends StatefulWidget {
  final Map<String, dynamic> profile;
  ProfilePage({required this.profile});
  @override
  _ProfilePageState createState() => _ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage> {
  TextEditingController? _name;
  String? _lang;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile['name'] as String?);
    _lang = widget.profile['language'] as String?;
  }

  Future<void> _save() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    await supabase.from('profiles').update({'name': _name!.text, 'language': _lang}).eq('id', user.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(controller: _name, decoration: InputDecoration(labelText: 'Имя')),
            DropdownButton<String>(
              value: _lang,
              items: ['English', 'Español', 'Deutsch', 'Français'].map((l) => DropdownMenuItem(child: Text(l), value: l)).toList(),
              onChanged: (v) => setState(() => _lang = v),
            ),
            ElevatedButton(onPressed: _save, child: Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}

// ...existing code...
class LessonListPage extends StatelessWidget {
  final String lang;
  LessonListPage({required this.lang});
  final lessons = [
    {'id': 1, 'title': 'Basics 1', 'duration': '5 min'},
    {'id': 2, 'title': 'Greetings', 'duration': '7 min'},
    {'id': 3, 'title': 'Numbers', 'duration': '6 min'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Уроки — $lang')),
      body: ListView(
        padding: EdgeInsets.all(12),
        children: lessons.map((l) => Card(
          child: ListTile(
            title: Text(l['title'] as String),
            subtitle: Text(l['duration'] as String),
            trailing: Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonPage(lesson: l))),
          ),
        )).toList(),
      ),
    );
  }
}

// ...existing code...
class LessonPage extends StatelessWidget {
  final Map lesson;
  LessonPage({required this.lesson});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(lesson['title'] as String)),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Container(height: 180, color: Colors.grey[300], child: Center(child: Icon(Icons.videocam, size: 64))),
            SizedBox(height: 12),
            Text('Короткое задание: переведите слово "Hello"'),
            SizedBox(height: 12),
            ElevatedButton(onPressed: () async {
              final user = supabase.auth.currentUser;
              if (user == null) return;
              final cur = (await supabase.from('profiles').select('xp').eq('id', user.id).single()) as Map;
              final newXp = (cur['xp'] as int) + 10;
              await supabase.from('profiles').update({'xp': newXp}).eq('id', user.id);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Правильно! +10 XP')));
            }, child: Text('Ответить')),
          ],
        ),
      ),
    );
  }
}

// ...existing code...
class PlacementTestPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Тест (A1–C1)')),
      body: Center(
        child: ElevatedButton(
          child: Text('Пройти тест (быстрая демонстрация)'),
          onPressed: () async {
            final user = supabase.auth.currentUser;
            if (user == null) return;
            await supabase.from('profiles').update({'level': 'A2'}).eq('id', user.id);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Тест завершён — уровень A2')));
          },
        ),
      ),
    );
  }
}

// ...existing code...
class MiniGameCard extends StatelessWidget {
  final void Function(int) onEarnXP;
  MiniGameCard({required this.onEarnXP});
  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(Icons.videogame_asset),
        title: Text('Мини-игра: Выбери перевод'),
        subtitle: Text('Нажмите, чтобы сыграть и заработать XP'),
        onTap: () async {
          final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => QuickQuizPage()));
          if (res == true) onEarnXP(15);
        },
      ),
    );
  }
}

// ...existing code...
class QuickQuizPage extends StatefulWidget {
  @override
  _QuickQuizPageState createState() => _QuickQuizPageState();
}
class _QuickQuizPageState extends State<QuickQuizPage> {
  final Map<String, dynamic> q = {
    'word': 'Apple',
    'options': ['Яблоко', 'Стол', 'Окно', 'Ручка'],
    'answer': 0
  };
  int? selected;
  @override
  Widget build(BuildContext context) {
    final options = q['options'] as List;
    return Scaffold(
      appBar: AppBar(title: Text('Мини-игра')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text('Что значит "${q['word']}"?', style: TextStyle(fontSize: 20)),
            ...List.generate(options.length, (i) {
              return RadioListTile<int>(
                value: i,
                groupValue: selected,
                title: Text(options[i] as String),
                onChanged: (v) => setState(() => selected = v),
              );
            }),
            ElevatedButton(
              onPressed: selected == null ? null : () {
                final correct = selected == (q['answer'] as int);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(correct ? 'Правильно +15 XP' : 'Неправильно')));
                Navigator.pop(context, correct);
              },
              child: Text('Проверить'),
            )
          ],
        ),
      ),
    );
  }
}
// ...existing code...