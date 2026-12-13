import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'backend.dart';

const teal = Color(0xff006957);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initBackend();
    runApp(const ProviderScope(child: Runner()));
  } catch (e, stackTrace) {
    reportError('initialize Firebase and start the app', e, stackTrace);
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Connection setup failed. ${message(e)}'),
            ),
          ),
        ),
      ),
    );
  }
}

final identity = StreamProvider<User?>((ref) => auth.authStateChanges());

final profile = FutureProvider.family<Data, String>((ref, id) async {
  final user = auth.currentUser;
  final tokenResult = user != null ? await user.getIdTokenResult(false) : null;
  final userDoc = await db.collection('users').doc(id).get();
  final docData = userDoc.data();

  final claimRole = tokenResult?.claims?['role'];
  final rawRole = docData?['role'] ?? claimRole ?? 'customer';
  final role = rawRole.toString();
  if (!const {'customer', 'restaurant', 'driver'}.contains(role)) {
    throw StateError('Unsupported account role: $role.');
  }

  final shop = (docData?['shop'] ?? tokenResult?.claims?['shop'] ?? '').toString();
  if (role == 'restaurant' && shop.isEmpty) {
    throw StateError('Kitchen account is missing its restaurant assignment.');
  }

  if (!userDoc.exists && user != null) {
    await db.collection('users').doc(id).set({
      'email': user.email ?? '',
      'role': role,
      'shop': shop,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    }, SetOptions(merge: true));
  }

  return {'uid': id, 'role': role, 'shop': shop};
});

class Runner extends ConsumerWidget {
  const Runner({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'The Food Runner',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: teal),
      scaffoldBackgroundColor: const Color(0xfff7f8f4),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff7f8f4)),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.symmetric(vertical: 5),
      ),
    ),
    home: ref
        .watch(identity)
        .when(
          loading: () => const Busy(),
          error: (e, stackTrace) => Problem(
            e,
            operation: 'listen to Firebase Authentication state',
            stackTrace: stackTrace,
          ),
          data: (u) => u == null
              ? const SignIn()
              : ref
                    .watch(profile(u.uid))
                    .when(
                      loading: () => const Busy(),
                      error: (e, stackTrace) => Problem(
                        e,
                        operation: 'load authenticated user role',
                        stackTrace: stackTrace,
                      ),
                      data: (p) => Home(key: ValueKey(u.uid), p: p),
                    ),
        ),
  );
}

class Busy extends StatelessWidget {
  const Busy({super.key});
  @override
  Widget build(BuildContext c) =>
      const Center(child: CircularProgressIndicator());
}

class Problem extends StatefulWidget {
  final Object error;
  final String operation;
  final StackTrace? stackTrace;
  const Problem(
    this.error, {
    required this.operation,
    this.stackTrace,
    super.key,
  });

  @override
  State<Problem> createState() => _ProblemState();
}

class _ProblemState extends State<Problem> {
  @override
  void initState() {
    super.initState();
    reportError(widget.operation, widget.error, widget.stackTrace);
  }

  @override
  void didUpdateWidget(covariant Problem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.error, widget.error) ||
        oldWidget.operation != widget.operation) {
      reportError(widget.operation, widget.error, widget.stackTrace);
    }
  }

  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      message(widget.error),
      style: TextStyle(color: Theme.of(c).colorScheme.error),
    ),
  );
}

Future<void> act(
  BuildContext c,
  Future<void> Function() fn, {
  required String operation,
}) async {
  try {
    await fn();
  } catch (e, stackTrace) {
    reportError(operation, e, stackTrace);
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(message(e))));
    }
  }
}

class SignIn extends StatefulWidget {
  const SignIn({super.key});
  @override
  State<SignIn> createState() => _SignIn();
}

class _SignIn extends State<SignIn> {
  final email = TextEditingController(),
      pass = TextEditingController(),
      shopCtrl = TextEditingController();
  int mode = 0;
  String selectedRole = 'customer';
  bool busy = false;
  String info = '';

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    shopCtrl.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final e = email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(e) ||
        (mode != 2 && pass.text.length < (mode == 1 ? 8 : 1))) {
      setState(
        () => info =
            'Enter a valid email and password (8 characters for signup).',
      );
      return;
    }
    if (mode == 1 &&
        selectedRole == 'restaurant' &&
        shopCtrl.text.trim().isEmpty) {
      setState(() => info = 'Enter a restaurant ID for a kitchen account.');
      return;
    }
    setState(() {
      busy = true;
      info = '';
    });
    final operation = mode == 2
        ? 'request password reset'
        : mode == 1
        ? 'create account'
        : 'sign in with email and password';
    try {
      if (mode == 2) {
        await auth.sendPasswordResetEmail(email: e);
        info = 'If the account exists, reset instructions have been requested.';
      } else if (mode == 1) {
        final cred = await auth.createUserWithEmailAndPassword(
          email: e,
          password: pass.text,
        );
        final uid = cred.user?.uid;
        if (uid != null) {
          await db.collection('users').doc(uid).set({
            'email': e,
            'role': selectedRole,
            'shop': selectedRole == 'restaurant' ? shopCtrl.text.trim() : '',
            'createdAt': DateTime.now().millisecondsSinceEpoch,
          }, SetOptions(merge: true));
        }
      } else {
        await auth.signInWithEmailAndPassword(email: e, password: pass.text);
      }
    } catch (e, stackTrace) {
      reportError(operation, e, stackTrace);
      info = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: const Color(0xff073e36),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        Icons.restaurant_menu,
                        size: 44,
                        color: Color(0xffffd38a),
                      ),
                      Icon(Icons.more_horiz, color: Colors.white54),
                      Icon(
                        Icons.delivery_dining,
                        size: 50,
                        color: Colors.white,
                      ),
                      Icon(Icons.more_horiz, color: Colors.white54),
                      Icon(
                        Icons.home_rounded,
                        size: 42,
                        color: Color(0xffffd38a),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'The Food Runner',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 22),
                Text(
                  [
                    'Sign in',
                    'Create account',
                    'Reset password',
                  ][mode],
                  style: Theme.of(c).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                if (mode != 2) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: pass,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                ],
                if (mode == 1) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(labelText: 'Account role'),
                    items: const [
                      DropdownMenuItem(value: 'customer', child: Text('Customer')),
                      DropdownMenuItem(value: 'restaurant', child: Text('Kitchen')),
                      DropdownMenuItem(value: 'driver', child: Text('Driver')),
                    ],
                    onChanged: busy
                        ? null
                        : (v) {
                            if (v != null) setState(() => selectedRole = v);
                          },
                  ),
                  if (selectedRole == 'restaurant') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: shopCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Restaurant document ID (e.g. shop_1)',
                      ),
                    ),
                  ],
                ],
                if (info.isNotEmpty)
                  Padding(padding: const EdgeInsets.all(8), child: Text(info)),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(
                    busy
                        ? 'Connecting…'
                        : ['Sign in', 'Register', 'Request reset'][mode],
                  ),
                ),
                Wrap(
                  children: [
                    for (final i in [0, 1, 2])
                      if (i != mode)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  mode = i;
                                  info = '';
                                }),
                          child: Text(
                            [
                              'Sign in',
                              'Create account',
                              'Forgot password?',
                            ][i],
                          ),
                        ),
                  ],
                ),
                if (!local && mode == 0)
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => act(c, () async {
                            final provider = GithubAuthProvider();
                            if (kIsWeb) {
                              await auth.signInWithPopup(provider);
                            } else {
                              await auth.signInWithProvider(provider);
                            }
                          }, operation: 'sign in with GitHub'),
                    child: const Text('Continue with GitHub'),
                  ),
                if (local && mode == 0) ...[
                  const Divider(),
                  const Text('Local demo accounts'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final id in [
                        'customer',
                        'kitchen',
                        'driver-a',
                        'driver-b',
                        'customer2',
                      ])
                        ActionChip(
                          label: Text(id),
                          onPressed: busy
                              ? null
                              : () {
                                  email.text = '$id@example.test';
                                  pass.text = 'RunnerDemo2026!';
                                  submit();
                                },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Home extends StatefulWidget {
  final Data p;
  const Home({super.key, required this.p});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  late GoRouter router;
  String get role => widget.p['role'];
  String get uid => widget.p['uid'];
  String get start => role == 'customer'
      ? '/browse'
      : role == 'restaurant'
      ? '/kitchen'
      : '/jobs';

  @override
  void initState() {
    super.initState();
    router = GoRouter(
      initialLocation: start,
      redirect: (_, s) {
        final path = s.uri.path;
        if ((['/browse', '/cart', '/history'].contains(path) ||
                    path.startsWith('/menu/')) &&
                role != 'customer' ||
            path == '/jobs' && role != 'driver' ||
            path == '/kitchen' && role != 'restaurant') {
          return start;
        }
        return null;
      },
      routes: [
        GoRoute(path: '/browse', builder: (_, s) => const Catalog()),
        GoRoute(
          path: '/menu/:id',
          builder: (_, s) => Menu(shop: s.pathParameters['id']!, uid: uid),
        ),
        GoRoute(
          path: '/cart',
          builder: (_, s) => Cart(uid: uid),
        ),
        GoRoute(
          path: '/jobs',
          builder: (_, s) => Jobs(uid: uid),
        ),
        GoRoute(
          path: '/kitchen',
          builder: (_, s) => Orders(p: widget.p),
        ),
        GoRoute(
          path: '/history',
          builder: (_, s) => Orders(p: widget.p),
        ),
        GoRoute(
          path: '/order/:id',
          builder: (_, s) => Order(p: widget.p, id: s.pathParameters['id']!),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, s) => SettingsPage(p: widget.p),
        ),
      ],
    );
    openNotification = (id, {required bool isOffer}) {
      tappedOrder = null;
      tappedOffer = false;
      if (isOffer) {
        router.go('/jobs');
      } else {
        router.push('/order/$id');
      }
    };
    if (tappedOrder != null) {
      final id = tappedOrder!;
      final isOffer = tappedOffer;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && tappedOrder != null) {
          openNotification?.call(id, isOffer: isOffer);
        }
      });
    }
  }

  @override
  void dispose() {
    openNotification = null;
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Router.withConfig(config: router);
}

class PageFrame extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget> actions;
  const PageFrame(this.title, this.body, {this.actions = const [], super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      leading: c.canPop()
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => c.pop(),
            )
          : null,
      actions: [
        ...actions,
        if (title != 'Account')
          IconButton(
            tooltip: 'Account',
            onPressed: () => c.push('/settings'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: body,
        ),
      ),
    ),
  );
}

Widget stack(List<Widget> items) => ListView(
  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
  children: items,
);

Widget headline(String s) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 12),
  child: Text(
    s,
    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
  ),
);

Widget empty(String s) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 6),
  child: Text(s),
);

Widget chip(String s) =>
    Chip(label: Text(s), visualDensity: VisualDensity.compact);

final shops = db.collection('restaurants');

class Catalog extends StatefulWidget {
  const Catalog({super.key});
  @override
  State<Catalog> createState() => _Catalog();
}

class _Catalog extends State<Catalog> {
  String query = '', cuisine = 'All';
  int price = 0;
  bool open = false;

  @override
  Widget build(BuildContext c) => PageFrame(
    'Browse',
    StreamBuilder(
      stream: shops.limit(20).snapshots(includeMetadataChanges: true),
      builder: (c, s) {
        if (s.hasError) {
          return Problem(
            s.error!,
            operation: 'listen to restaurant catalog',
            stackTrace: s.stackTrace,
          );
        }
        if (!s.hasData) return const Busy();
        final docs = s.data!.docs;
        final rows = docs.where((r) {
          final d = r.data();
          return (!open || (d['open'] == true)) &&
              (price == 0 || price == d['tier']) &&
              (cuisine == 'All' || d['cuisine'] == cuisine) &&
              ('${d['name']} ${d['cuisine']}').toLowerCase().contains(
                query.toLowerCase(),
              );
        });
        return stack([
          headline('Where are we ordering from?'),
          TextField(
            maxLength: 60,
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Restaurant or cuisine',
            ),
          ),
          Wrap(
            spacing: 10,
            children: [
              FilterChip(
                label: const Text('Open now'),
                selected: open,
                onSelected: (v) => setState(() => open = v),
              ),
              DropdownButton(
                value: cuisine,
                items: {
                  'All',
                  ...docs.map((d) => (d.data()['cuisine'] ?? 'General').toString()),
                }.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() => cuisine = v!),
              ),
              DropdownButton(
                value: price,
                items: [
                  for (int i = 0; i < 5; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(i == 0 ? 'All prices' : 'Tier $i'),
                    ),
                ],
                onChanged: (v) => setState(() => price = v!),
              ),
            ],
          ),
          if (s.data!.metadata.isFromCache) chip('Cached catalog'),
          if (rows.isEmpty)
            empty(
              'No matching restaurants. Add restaurants in Firestore or adjust filters.',
            ),
          for (final r in rows)
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.restaurant)),
                title: Text((r.data()['name'] ?? r.id).toString()),
                subtitle: Text(
                  "${r.data()['cuisine'] ?? 'Kitchen'}  ·  Tier ${r.data()['tier'] ?? 1}  ·  ${(r.data()['open'] ?? true) ? 'Open' : 'Closed'}",
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => c.push('/menu/${r.id}'),
              ),
            ),
        ]);
      },
    ),
    actions: [
      IconButton(
        tooltip: 'My orders',
        onPressed: () => c.push('/history'),
        icon: const Icon(Icons.receipt_long),
      ),
      IconButton(
        tooltip: 'Cart',
        onPressed: () => c.push('/cart'),
        icon: const Icon(Icons.shopping_bag_outlined),
      ),
    ],
  );
}

Data cartFor(String uid) => jsonDecode(prefs.getString('cart:$uid') ?? '{}');
Future<void> saveCart(String uid, Data cart) =>
    prefs.setString('cart:$uid', jsonEncode(cart));

class Menu extends StatelessWidget {
  final String shop, uid;
  const Menu({required this.shop, required this.uid, super.key});
  @override
  Widget build(BuildContext c) => PageFrame(
    'Menu',
    StreamBuilder(
      stream: shops.doc(shop).snapshots(),
      builder: (c, r) {
        if (r.hasError) {
          return Problem(
            r.error!,
            operation: 'listen to restaurant details',
            stackTrace: r.stackTrace,
          );
        }
        if (!r.hasData) return const Busy();
        final d = r.data!.data();
        if (d == null) return empty('Restaurant unavailable.');
        final isOpen = d['open'] != false;
        return StreamBuilder(
          stream: shops.doc(shop).collection('menu').snapshots(),
          builder: (c, s) {
            if (s.hasError) {
              return Problem(
                s.error!,
                operation: 'listen to restaurant menu',
                stackTrace: s.stackTrace,
              );
            }
            if (!s.hasData) return const Busy();
            final docs = s.data!.docs.toList()
              ..sort(
                (a, b) => (a.data()['category'] ?? '').toString().compareTo(
                  (b.data()['category'] ?? '').toString(),
                ),
              );
            String last = '';
            final list = <Widget>[
              CoverImage(shop: shop),
              headline((d['name'] ?? shop).toString()),
              Text(isOpen ? 'Open for orders' : 'Closed for orders'),
            ];
            for (final row in docs) {
              final m = row.data();
              final cat = (m['category'] ?? 'Menu').toString();
              if (cat != last) {
                last = cat;
                list.add(headline(last));
              }
              final available = m['available'] != false;
              final cents = (m['cents'] as num?) ?? 0;
              list.add(
                Card(
                  child: ListTile(
                    title: Text((m['title'] ?? 'Item').toString()),
                    subtitle: Text(available ? money(cents) : 'Sold out'),
                    trailing: IconButton(
                      tooltip: 'Add to cart',
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: isOpen && available
                          ? () => act(c, () async {
                              var cart = cartFor(uid);
                              if (cart['pending'] == true) {
                                throw Exception(
                                  'Resolve the submitted cart first.',
                                );
                              }
                              if (cart.isEmpty) {
                                cart = {
                                  'shop': shop,
                                  'name': (d['name'] ?? shop).toString(),
                                  'key': const Uuid().v4(),
                                  'lines': <String, dynamic>{},
                                  'note': '',
                                };
                              }
                              if (cart['shop'] != shop) {
                                throw Exception(
                                  'Clear your other restaurant cart first.',
                                );
                              }
                              final items = cart['lines'] as Map;
                              final qty = (items[row.id]?['qty'] ?? 0) + 1;
                              if (qty > 20 ||
                                  !items.containsKey(row.id) &&
                                      items.length >= 10) {
                                throw Exception('Cart limit reached.');
                              }
                              items[row.id] = {
                                ...m,
                                'id': row.id,
                                'title': (m['title'] ?? 'Item').toString(),
                                'cents': cents,
                                'qty': qty,
                              };
                              await saveCart(uid, cart);
                              if (c.mounted) {
                                ScaffoldMessenger.of(c).showSnackBar(
                                  SnackBar(
                                    content: Text('Added ${m['title']}'),
                                    duration: const Duration(milliseconds: 650),
                                  ),
                                );
                              }
                            }, operation: 'add menu item to local cart')
                          : null,
                    ),
                  ),
                ),
              );
            }
            return stack(list);
          },
        );
      },
    ),
    actions: [
      IconButton(
        tooltip: 'Cart',
        onPressed: () => c.push('/cart'),
        icon: const Icon(Icons.shopping_bag),
      ),
    ],
  );
}

class Cart extends StatefulWidget {
  final String uid;
  const Cart({super.key, required this.uid});
  @override
  State<Cart> createState() => _Cart();
}

class _Cart extends State<Cart> {
  late Data cart;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    cart = cartFor(widget.uid);
  }

  Future<void> persist() async {
    await saveCart(widget.uid, cart);
    if (mounted) setState(() {});
  }

  Future<void> place() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      cart['pending'] = true;
      await persist();
      final lines = Map<String, dynamic>.from(cart['lines'] as Map);
      final items = lines.values
          .map(
            (v) => {
              'id': v['id'],
              'title': v['title'],
              'cents': (v['cents'] as num?) ?? 0,
              'qty': (v['qty'] as num?) ?? 1,
            },
          )
          .toList();
      final total = items.fold<num>(
        0,
        (sum, item) => sum + (item['cents'] as num) * (item['qty'] as num),
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      final orderRef = db.collection('orders').doc();
      final batch = db.batch();
      batch.set(orderRef, {
        'shop': cart['shop'],
        'restaurant': cart['name'] ?? cart['shop'],
        'customer': widget.uid,
        'items': items,
        'total': total,
        'note': (cart['note'] ?? '').toString(),
        'stage': 'placed',
        'version': 1,
        'driver': null,
        'created': now,
      });
      batch.set(orderRef.collection('events').doc(), {
        'stage': 'placed',
        'role': 'customer',
        'by': widget.uid,
        'version': 1,
        'at': now,
      });
      await batch.commit();

      cart = {};
      await persist();
      await logAction('order_submitted');
      if (mounted) context.go('/order/${orderRef.id}');
    } catch (_) {
      cart['pending'] = false;
      await persist();
      rethrow;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final lines = (cart['lines'] as Map?) ?? {};
    final locked = cart['pending'] == true;
    return PageFrame(
      'Your cart',
      lines.isEmpty
          ? stack([
              empty('Your cart is empty.'),
              FilledButton(
                onPressed: () => c.go('/browse'),
                child: const Text('Browse restaurants'),
              ),
            ])
          : stack([
              headline((cart['name'] ?? 'Order').toString()),
              for (final v in lines.values)
                Card(
                  child: ListTile(
                    title: Text(v['title'].toString()),
                    subtitle: Text(
                      money(((v['cents'] as num?) ?? 0) * ((v['qty'] as num?) ?? 1)),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: locked
                              ? null
                              : () {
                                  v['qty'] = (v['qty'] as int) - 1;
                                  if (v['qty'] <= 0) lines.remove(v['id']);
                                  if (lines.isEmpty) cart = {};
                                  persist();
                                },
                          icon: const Icon(Icons.remove),
                        ),
                        Text("${v['qty']}"),
                        IconButton(
                          onPressed: locked || (v['qty'] as int) >= 20
                              ? null
                              : () {
                                  v['qty'] = (v['qty'] as int) + 1;
                                  persist();
                                },
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ),
                ),
              TextFormField(
                initialValue: (cart['note'] ?? '').toString(),
                enabled: !locked,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Delivery note (optional)',
                ),
                onChanged: (v) {
                  cart['note'] = v;
                  saveCart(widget.uid, cart);
                },
              ),
              headline(
                'Subtotal  ${money(lines.values.fold<num>(0, (sum, v) => sum + ((v['qty'] as num?) ?? 0) * ((v['cents'] as num?) ?? 0)))}',
              ),
              if (locked)
                const Text(
                  'Checking the same order request. Retry after reconnecting.',
                ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () => act(c, place, operation: 'place order'),
                child: Text(
                  busy
                      ? 'Sending…'
                      : locked
                      ? 'Retry same order'
                      : 'Place order',
                ),
              ),
              if (!locked)
                TextButton(
                  onPressed: () {
                    cart = {};
                    persist();
                  },
                  child: const Text('Clear cart'),
                ),
            ]),
    );
  }
}

class Orders extends StatelessWidget {
  final Data p;
  const Orders({super.key, required this.p});
  @override
  Widget build(BuildContext c) {
    final kitchen = p['role'] == 'restaurant';
    return PageFrame(
      kitchen ? 'Kitchen orders' : 'My orders',
      StreamBuilder(
        stream: db
            .collection('orders')
            .where(
              kitchen ? 'shop' : 'customer',
              isEqualTo: kitchen ? p['shop'] : p['uid'],
            )
            .snapshots(includeMetadataChanges: true),
        builder: (c, s) {
          if (s.hasError) {
            return Problem(
              s.error!,
              operation: kitchen
                  ? 'listen to kitchen order queue'
                  : 'listen to customer order history',
              stackTrace: s.stackTrace,
            );
          }
          if (!s.hasData) return const Busy();
          final docs = s.data!.docs.toList()
            ..sort(
              (a, b) => ((b.data()['created'] as int?) ?? 0).compareTo(
                (a.data()['created'] as int?) ?? 0,
              ),
            );
          return stack([
            headline(kitchen ? 'Kitchen queue' : 'Order history'),
            if (s.data!.metadata.isFromCache)
              chip('Cached orders • reconnect to update'),
            if (docs.isEmpty)
              empty(
                kitchen
                    ? 'New orders will appear here.'
                    : 'Place your first order to see its progress.',
              ),
            for (final d in docs) orderTile(c, d),
          ]);
        },
      ),
    );
  }
}

Widget orderTile(BuildContext c, QueryDocumentSnapshot<Data> d) {
  final data = d.data();
  return Card(
    child: ListTile(
      title: Text((data['restaurant'] ?? data['shop'] ?? 'Order').toString()),
      subtitle: Text(
        '${data['stage'] ?? 'placed'}  ·  ${money((data['total'] as num?) ?? 0)}  ·  #${d.id.substring(0, 6)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => c.push('/order/${d.id}'),
    ),
  );
}

class Jobs extends StatefulWidget {
  final String uid;
  const Jobs({required this.uid, super.key});
  @override
  State<Jobs> createState() => _Jobs();
}

class _Jobs extends State<Jobs> {
  Timer? timer;
  bool online = false, working = false;
  String info = '';

  @override
  void initState() {
    super.initState();
    _loadPresence();
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (online) refresh();
    });
  }

  Future<void> _loadPresence() async {
    try {
      final doc = await db.collection('drivers').doc(widget.uid).get();
      if (mounted && doc.exists && doc.data()?['online'] == true) {
        setState(() => online = true);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (working) return;
    working = true;
    try {
      await db.collection('drivers').doc(widget.uid).set({
        'uid': widget.uid,
        'online': online,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
      info = '';
    } catch (e, stackTrace) {
      reportError('update driver availability', e, stackTrace);
      online = false;
      info = message(e);
    } finally {
      working = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> respond(String id, String next) async {
    await act(
      context,
      () async {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (next == 'decline') {
          await db
              .collection('orders')
              .doc(id)
              .collection('declines')
              .doc(widget.uid)
              .set({'driver': widget.uid, 'at': now});
        } else if (next == 'assigned') {
          await db.runTransaction((tx) async {
            final orderRef = db.collection('orders').doc(id);
            final availRef = db.collection('availableOrders').doc(id);
            final snap = await tx.get(orderRef);
            if (!snap.exists) throw Exception('Order no longer exists.');
            final currentVersion = ((snap.data()?['version'] as int?) ?? 1);
            tx.update(orderRef, {
              'stage': 'assigned',
              'driver': widget.uid,
              'version': currentVersion + 1,
            });
            tx.delete(availRef);
            tx.set(orderRef.collection('events').doc(), {
              'stage': 'assigned',
              'role': 'driver',
              'by': widget.uid,
              'version': currentVersion + 1,
              'at': now,
            });
          });
        }
        await logAction('driver_offer_response');
        if (next == 'assigned' && mounted) context.push('/order/$id');
      },
      operation: next == 'assigned'
          ? 'accept driver offer'
          : 'decline driver offer',
    );
    await refresh();
  }

  Widget offerTile(
    BuildContext c,
    QueryDocumentSnapshot<Data> order, {
    required bool enabled,
  }) => StreamBuilder<DocumentSnapshot<Data>>(
    stream: db
        .collection('orders')
        .doc(order.id)
        .collection('declines')
        .doc(widget.uid)
        .snapshots(),
    builder: (c, decline) {
      if (decline.hasError) {
        return Problem(
          decline.error!,
          operation: 'listen to this driver offer preference',
          stackTrace: decline.stackTrace,
        );
      }
      if (decline.data?.exists == true) {
        return Card(
          child: ListTile(
            title: Text((order.data()['restaurant'] ?? 'Order').toString()),
            subtitle: const Text('You declined this offer.'),
          ),
        );
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (order.data()['restaurant'] ?? 'Order').toString(),
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const Text('Ready for pickup'),
              Wrap(
                children: [
                  FilledButton(
                    onPressed: enabled
                        ? () => respond(order.id, 'assigned')
                        : null,
                    child: const Text('Accept'),
                  ),
                  TextButton(
                    onPressed: enabled
                        ? () => respond(order.id, 'decline')
                        : null,
                    child: const Text('Decline'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext c) => PageFrame(
    'Driver jobs',
    StreamBuilder<QuerySnapshot<Data>>(
      stream: db
          .collection('availableOrders')
          .where('stage', isEqualTo: 'ready')
          .snapshots(includeMetadataChanges: true),
      builder: (c, available) => StreamBuilder<QuerySnapshot<Data>>(
        stream: db
            .collection('orders')
            .where('driver', isEqualTo: widget.uid)
            .snapshots(includeMetadataChanges: true),
        builder: (c, assigned) => stack([
          SwitchListTile(
            title: const Text('Available for pickups'),
            value: online,
            onChanged: working
                ? null
                : (v) {
                    setState(() => online = v);
                    refresh();
                  },
          ),
          if (info.isNotEmpty) Text(info),
          headline('Open offers'),
          if (available.hasError)
            Problem(
              available.error!,
              operation: 'listen to ready driver offers',
              stackTrace: available.stackTrace,
            )
          else if (!available.hasData)
            const Busy()
          else if (!online)
            empty('Go online to see ready orders.'),
          if (available.hasData && online && available.data!.docs.isNotEmpty)
            chip('${available.data!.docs.length} ready offer updates'),
          if (available.hasData &&
              online &&
              available.data!.metadata.isFromCache)
            chip('Cached offers • reconnect before accepting'),
          if (available.hasData && online && available.data!.docs.isEmpty)
            empty('No ready orders available.'),
          if (available.hasData && online)
            for (final order in available.data!.docs)
              offerTile(
                c,
                order,
                enabled: !working && !available.data!.metadata.isFromCache,
              ),
          OutlinedButton(
            onPressed: working ? null : refresh,
            child: const Text('Refresh availability'),
          ),
          headline('My deliveries'),
          if (assigned.hasError)
            Problem(
              assigned.error!,
              operation: 'listen to driver deliveries',
              stackTrace: assigned.stackTrace,
            )
          else if (!assigned.hasData)
            const Busy()
          else if (assigned.data!.docs.isEmpty)
            empty('Your accepted jobs appear here.')
          else
            for (final o in assigned.data!.docs) orderTile(c, o),
        ]),
      ),
    ),
  );
}

class Order extends StatefulWidget {
  final String id;
  final Data p;
  const Order({required this.id, required this.p, super.key});
  @override
  State<Order> createState() => _Order();
}

class _Order extends State<Order> {
  bool busy = false;
  late final DocumentReference<Data> ref;
  Timer? clock;
  bool share = false;
  int waypoint = 0;

  @override
  void initState() {
    super.initState();
    ref = db.collection('orders').doc(widget.id);
    clock = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  Future<void> action(
    Future<void> Function() fn, {
    required String operation,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    await act(context, fn, operation: operation);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _setStage(String nextStage, Data currentOrder) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Order not found.');
      final data = snap.data()!;
      final ver = ((data['version'] as int?) ?? 1) + 1;
      tx.update(ref, {'stage': nextStage, 'version': ver});
      if (nextStage == 'ready') {
        tx.set(db.collection('availableOrders').doc(widget.id), {
          'orderId': widget.id,
          'restaurant': data['restaurant'] ?? currentOrder['restaurant'] ?? 'Order',
          'shop': data['shop'] ?? currentOrder['shop'] ?? '',
          'stage': 'ready',
          'created': data['created'] ?? now,
          'updatedAt': now,
        }, SetOptions(merge: true));
      } else {
        tx.delete(db.collection('availableOrders').doc(widget.id));
      }
      tx.set(ref.collection('events').doc(), {
        'stage': nextStage,
        'role': widget.p['role'],
        'by': widget.p['uid'],
        'version': ver,
        'at': now,
      });
    });
  }

  Future<void> sendPoint() async {
    if (!share) {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw Exception(
          'Foreground permission is needed to share a demo waypoint.',
        );
      }
    } else {
      final perm = await Geolocator.checkPermission();
      if (![
        LocationPermission.always,
        LocationPermission.whileInUse,
      ].contains(perm)) {
        await ref.collection('tracking').doc('current').set({
          'active': false,
          'at': DateTime.now().millisecondsSinceEpoch,
        }, SetOptions(merge: true));
        share = false;
        throw Exception('Sharing stopped. Location permission was removed.');
      }
    }
    final last = (await ref.collection('tracking').doc('current').get()).data();
    waypoint = last == null ? 0 : (((last['point'] as int?) ?? 0) + 1).clamp(0, 4);
    const coords = [
      [33.7537, -84.3863],
      [33.7560, -84.3880],
      [33.7590, -84.3910],
      [33.7620, -84.3940],
      [33.7650, -84.3970],
    ];
    final pt = coords[waypoint];
    await ref.collection('tracking').doc('current').set({
      'active': true,
      'point': waypoint,
      'lat': pt[0],
      'lng': pt[1],
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    share = true;
  }

  Future<void> editReview(BuildContext c) async {
    final uid = widget.p['uid'];
    Data? prior;
    String? prefillWarning;
    try {
      prior = (await ref
              .collection('reviews')
              .doc(uid)
              .get(const GetOptions(source: Source.cache)))
          .data();
    } catch (e, stackTrace) {
      reportError('read cached order review', e, stackTrace);
    }
    if (prior == null) {
      try {
        prior = (await ref
                .collection('reviews')
                .doc(uid)
                .get()
                .timeout(const Duration(seconds: 2)))
            .data();
      } catch (e, stackTrace) {
        reportError('load existing order review', e, stackTrace);
        prefillWarning =
            'Could not load your saved review. You can still write a new one.';
      }
    }

    if (!c.mounted) return;
    final key = 'review:$uid:${widget.id}';
    final draft = prefs.getString(key);
    final seed = draft != null ? jsonDecode(draft) : prior;
    int rating = ((seed?['rating'] as int?) ?? 5).clamp(1, 5);
    String comment = (seed?['comment'] ?? '').toString();
    final ok = await showDialog<bool>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Your review'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (prefillWarning != null)
                Text(
                  prefillWarning,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              DropdownButton<int>(
                value: rating,
                items: [
                  for (int i = 1; i <= 5; i++)
                    DropdownMenuItem(value: i, child: Text('$i stars')),
                ],
                onChanged: (i) => set(() => rating = i!),
              ),
              TextFormField(
                initialValue: comment,
                maxLength: 500,
                onChanged: (v) => comment = v,
                decoration: const InputDecoration(
                  labelText: 'Comment (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await prefs.setString(
      key,
      jsonEncode({'rating': rating, 'comment': comment}),
    );
    await ref.collection('reviews').doc(uid).set({
      'customer': uid,
      'rating': rating,
      'comment': comment,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
    await prefs.remove(key);
    if (c.mounted) {
      ScaffoldMessenger.of(
        c,
      ).showSnackBar(const SnackBar(content: Text('Review saved.')));
    }
  }

  @override
  Widget build(BuildContext c) => PageFrame(
    'Order details',
    StreamBuilder(
      stream: ref.snapshots(includeMetadataChanges: true),
      builder: (c, s) {
        if (s.hasError) {
          return Problem(
            s.error!,
            operation: 'listen to order details',
            stackTrace: s.stackTrace,
          );
        }
        if (!s.hasData) return const Busy();
        final o = s.data!.data();
        if (o == null) return empty('Order unavailable.');
        final role = widget.p['role'], stage = (o['stage'] ?? 'placed').toString();
        final items = (o['items'] as List?) ?? const [];
        final next = role == 'restaurant'
            ? {
                'placed': ['accepted', 'rejected'],
                'accepted': ['preparing'],
                'preparing': ['ready'],
              }[stage]
            : role == 'driver'
            ? {
                'assigned': ['picked_up'],
                'picked_up': ['delivered'],
              }[stage]
            : null;

        return stack([
          Text('#${widget.id.substring(0, 6).toUpperCase()}'),
          headline((o['restaurant'] ?? o['shop'] ?? 'Order').toString()),
          Wrap(
            spacing: 8,
            children: [
              chip(stage.replaceAll('_', ' ')),
              if (s.data!.metadata.isFromCache)
                chip('Cached • reconnect for updates'),
            ],
          ),
          for (final i in items)
            ListTile(
              title: Text((i['title'] ?? 'Item').toString()),
              subtitle: Text('Quantity ${i['qty'] ?? 1}'),
              trailing: Text(
                money(((i['qty'] as num?) ?? 1) * ((i['cents'] as num?) ?? 0)),
              ),
            ),
          Text('Subtotal  ${money((o['total'] as num?) ?? 0)}'),
          if ((o['note'] ?? '').toString().isNotEmpty)
            Text('Delivery note: ${o['note']}'),
          if (o['driver'] != null) Text('Assigned driver: ${o['driver']}'),
          if (next != null)
            Wrap(
              spacing: 8,
              children: [
                for (final n in next)
                  FilledButton(
                    onPressed: busy || s.data!.metadata.isFromCache
                        ? null
                        : () => action(
                            () => _setStage(n, o),
                            operation: 'change order status to $n',
                          ),
                    child: Text(
                      {
                        'accepted': 'Accept order',
                        'rejected': 'Reject order',
                        'preparing': 'Start preparing',
                        'ready': 'Mark ready',
                        'picked_up': 'Confirm pickup',
                        'delivered': 'Complete delivery',
                      }[n]!,
                    ),
                  ),
              ],
            ),
          if (['assigned', 'picked_up'].contains(stage)) ...[
            headline('Delivery progress'),
            StreamBuilder(
              stream: ref.collection('tracking').doc('current').snapshots(),
              builder: (c, t) {
                if (t.hasError) {
                  return Problem(
                    t.error!,
                    operation: 'listen to delivery tracking',
                    stackTrace: t.stackTrace,
                  );
                }
                final point = t.data?.data();
                if (point == null || point['point'] == null) {
                  return const Text(
                    'Location unavailable. Order updates continue.',
                  );
                }
                final age =
                    ((DateTime.now().millisecondsSinceEpoch -
                                ((point['at'] as int?) ?? 0)) /
                            1000)
                        .floor();
                final ptIndex = ((point['point'] as int?) ?? 0).clamp(0, 4);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(value: ptIndex / 4),
                    Text(
                      "${ptIndex * 25}%  ·  ${age >= lost ? 'Location lost' : age >= stale ? 'Stale location' : 'Fresh sample'}  ·  ${age}s ago",
                    ),
                    if (age < lost)
                      Text(
                        "Demo coordinates: ${point['lat']}, ${point['lng']}",
                      ),
                  ],
                );
              },
            ),
            if (role == 'driver')
              Wrap(
                children: [
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => action(
                            sendPoint,
                            operation: 'share delivery waypoint',
                          ),
                    child: const Text('Share next synthetic waypoint'),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => action(() async {
                            await ref.collection('tracking').doc('current').set({
                              'active': false,
                              'at': DateTime.now().millisecondsSinceEpoch,
                            }, SetOptions(merge: true));
                            share = false;
                          }, operation: 'stop delivery tracking'),
                    child: const Text('Stop sharing'),
                  ),
                ],
              ),
          ],
          if (role == 'customer' && stage == 'delivered') ...[
            StreamBuilder(
              stream: ref
                  .collection('reviews')
                  .doc(widget.p['uid'])
                  .snapshots(),
              builder: (c, r) {
                if (r.hasError) {
                  return Problem(
                    r.error!,
                    operation: 'listen to customer review',
                    stackTrace: r.stackTrace,
                  );
                }
                final v = r.data?.data();
                return Text(
                  v == null
                      ? 'No review yet.'
                      : "Your review: ${v['rating']}/5  ${v['comment']}",
                );
              },
            ),
            if (prefs.containsKey('review:${widget.p['uid']}:${widget.id}'))
              const Text('Review draft saved locally. Retry to sync.'),
            FilledButton(
              onPressed: busy
                  ? null
                  : () => action(
                      () => editReview(c),
                      operation: 'save customer review',
                    ),
              child: const Text('Write or edit review'),
            ),
          ],
          headline('Order timeline'),
          StreamBuilder(
            stream: ref.collection('events').orderBy('version').snapshots(),
            builder: (c, h) {
              if (h.hasError) {
                return Problem(
                  h.error!,
                  operation: 'listen to order timeline',
                  stackTrace: h.stackTrace,
                );
              }
              return Column(
                children: [
                  for (final e
                      in h.data?.docs ?? <QueryDocumentSnapshot<Data>>[])
                    ListTile(
                      leading: const Icon(
                        Icons.check_circle_outline,
                        color: teal,
                      ),
                      title: Text((e.data()['stage'] ?? '').toString().replaceAll('_', ' ')),
                      subtitle: Text(
                        '${e.data()['role'] ?? ''}   ·   ${DateTime.fromMillisecondsSinceEpoch((e.data()['at'] as int?) ?? 0).toLocal().toString().substring(11, 19)}',
                      ),
                    ),
                ],
              );
            },
          ),
          if (!c.canPop())
            TextButton(
              onPressed: () => c.go(
                role == 'customer'
                    ? '/history'
                    : role == 'restaurant'
                    ? '/kitchen'
                    : '/jobs',
              ),
              child: const Text('Back to orders'),
            ),
        ]);
      },
    ),
  );
}

class SettingsPage extends StatefulWidget {
  final Data p;
  const SettingsPage({required this.p, super.key});
  @override
  State<SettingsPage> createState() => _SettingsPage();
}

class _SettingsPage extends State<SettingsPage> {
  double? upload;
  String info = '';

  Future<void> cover() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final b = await file.readAsBytes();
    if (b.length > 2097152 ||
        b.length < 8 ||
        b[0] != 137 ||
        b[1] != 80 ||
        b[2] != 78 ||
        b[3] != 71) {
      throw Exception('Choose a PNG image up to 2 MiB.');
    }
    final task = FirebaseStorage.instance
        .ref('menus/${widget.p['shop']}/cover.png')
        .putData(b, SettableMetadata(contentType: 'image/png'));
    final sub = task.snapshotEvents.listen(
      (e) {
        if (mounted) setState(() => upload = e.bytesTransferred / e.totalBytes);
      },
      onError: (Object error, StackTrace stackTrace) {
        reportError('track restaurant cover upload', error, stackTrace);
      },
    );
    try {
      await task;
      if (mounted) setState(() => info = 'Restaurant cover uploaded.');
    } finally {
      await sub.cancel();
      if (mounted) setState(() => upload = null);
    }
  }

  @override
  Widget build(BuildContext c) => PageFrame(
    'Account',
    stack([
      headline(auth.currentUser?.email ?? 'Account'),
      chip(widget.p['role'] == 'restaurant' ? 'Kitchen' : widget.p['role']),
      Text(
        local
            ? 'Connected to the local Firebase emulators.'
            : 'Connected to your Firebase project.',
      ),
      if (widget.p['role'] == 'restaurant') ...[
        OutlinedButton.icon(
          onPressed: upload != null
              ? null
              : () => act(c, cover, operation: 'upload restaurant cover'),
          icon: const Icon(Icons.photo_outlined),
          label: const Text('Upload restaurant cover (PNG)'),
        ),
        if (upload != null) LinearProgressIndicator(value: upload),
      ],
      if (!local)
        OutlinedButton(
          onPressed: () => act(c, () async {
            final settings = await FirebaseMessaging.instance
                .requestPermission();
            if (settings.authorizationStatus == AuthorizationStatus.denied) {
              throw Exception('Notification permission denied.');
            }
            final t = await FirebaseMessaging.instance.getToken();
            if (t == null) {
              throw Exception(
                'Firebase did not provide a device token. Check the Android notification configuration.',
              );
            }
            await db.collection('users').doc(widget.p['uid']).set({
              'fcmToken': t,
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            }, SetOptions(merge: true));
            if (mounted) setState(() => info = 'Notifications enabled.');
          }, operation: 'enable order notifications'),
          child: const Text('Enable order notifications'),
        ),
      if (info.isNotEmpty) Text(info),
      const SizedBox(height: 16),
      FilledButton.tonal(
        onPressed: () => act(c, () async {
          if (!local) {
            final t = await FirebaseMessaging.instance.getToken();
            if (t != null) {
              await db.collection('users').doc(widget.p['uid']).set({
                'fcmToken': FieldValue.delete(),
              }, SetOptions(merge: true));
            }
          }
          if (widget.p['role'] == 'driver') {
            await db.collection('drivers').doc(widget.p['uid']).set({
              'online': false,
              'updatedAt': DateTime.now().millisecondsSinceEpoch,
            }, SetOptions(merge: true));
          }
          await auth.signOut();
        }, operation: 'sign out and clear account presence'),
        child: const Text('Sign out'),
      ),
    ]),
  );
}

class CoverImage extends StatefulWidget {
  final String shop;
  const CoverImage({required this.shop, super.key});
  @override
  State<CoverImage> createState() => _CoverImage();
}

class _CoverImage extends State<CoverImage> {
  late final Future<Uint8List?> bytes = _loadCover();

  Future<Uint8List?> _loadCover() async {
    try {
      return await FirebaseStorage.instance
          .ref('menus/${widget.shop}/cover.png')
          .getData(2097152);
    } catch (e, stackTrace) {
      reportError('load restaurant cover image', e, stackTrace);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: FutureBuilder<Uint8List?>(
      future: bytes,
      builder: (c, s) {
        if (s.hasData && s.data != null) {
          return Image.memory(
            s.data!,
            height: 136,
            width: double.infinity,
            fit: BoxFit.cover,
          );
        }
        return Container(
          height: 106,
          color: const Color(0xffd8e8d8),
          alignment: Alignment.center,
          child: s.hasError
              ? const Text(
                  'Cover unavailable. Check your connection and Storage access.',
                  textAlign: TextAlign.center,
                )
              : const Icon(
                  Icons.ramen_dining,
                  color: Color(0xff125746),
                  size: 62,
                ),
        );
      },
    ),
  );
}