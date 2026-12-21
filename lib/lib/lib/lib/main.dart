import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'db_helper.dart';
import 'pdf_helper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MosqueHisabApp());
}

class MosqueHisabApp extends StatelessWidget {
  const MosqueHisabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'মসজিদ হিসাব',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF065F46),
        scaffoldBackgroundColor: const Color(0xFFF3F6F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF065F46),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const MainHomePage(),
    );
  }
}

class MainHomePage extends StatefulWidget {
  const MainHomePage({super.key});

  @override
  State<MainHomePage> createState() => _MainHomePageState();
}

class _MainHomePageState extends State<MainHomePage> {
  int _currentIndex = 0;
  DateTime _selectedMonth = DateTime.now();

  MosqueSettings? _settings;
  BalanceSummary _summary = BalanceSummary(
      cashInHand: 0,
      bankBalance: 0,
      totalBalance: 0,
      monthIncome: 0,
      monthExpense: 0);
  List<TransactionModel> _recentTx = [];
  List<TransactionModel> _monthTx = [];
  List<DonorModel> _donors = [];
  Set<int> _paidDonorIds = {};
  List<ProjectModel> _projects = [];
  Map<int, double> _projectTotals = {};

  String _txFilter = 'all'; // 'all', 'income', 'expense', 'transfer'
  bool _loading = true;

  String get _yearMonthStr =>
      '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    final db = DBHelper.instance;
    final settings = await db.getSettings();
    final nowYm =
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
    final summary = await db.getBalanceSummary(
        _currentIndex == 0 ? nowYm : _yearMonthStr);
    final recent = await db.getTransactions(limit: 8);
    final monthTx = await db.getTransactions(
        yearMonth: _yearMonthStr, typeFilter: _txFilter);
    final donors = await db.getDonors();
    final paidIds = await db.getPaidDonorIdsForMonth(_yearMonthStr);
    final projects = await db.getProjects();

    final projTotals = <int, double>{};
    for (final p in projects) {
      if (p.id != null) {
        projTotals[p.id!] = await db.getProjectTotalExpense(p.id!);
      }
    }

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _summary = summary;
      _recentTx = recent;
      _monthTx = monthTx;
      _donors = donors;
      _paidDonorIds = paidIds;
      _projects = projects;
      _projectTotals = projTotals;
      _loading = false;
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    });
    _refreshData();
  }

  @override
  Widget build(BuildContext context) {
    final mosqueName = _settings?.mosqueName ?? 'বায়তুন নূর জামে মসজিদ';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mosqueName,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const Text('প্রতিদিনের স্বচ্ছ আয়-ব্যয়ের হিসাব',
                style: TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'জুমার বাটি নোট কাউন্টার',
            icon: const Icon(Icons.calculate_outlined),
            onPressed: _openNoteCounterDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _currentIndex,
              children: [
                _buildDashboardTab(),
                _buildLedgerTab(),
                _buildDonorsAndProjectsTab(),
                _buildReportsAndSettingsTab(),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          setState(() => _currentIndex = idx);
          _refreshData();
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'হোম'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'হিসাব'),
          NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined),
              selectedIcon: Icon(Icons.volunteer_activism),
              label: 'দাতা ও কাজ'),
          NavigationDestination(
              icon: Icon(Icons.picture_as_pdf_outlined),
              selectedIcon: Icon(Icons.picture_as_pdf),
              label: 'রিপোর্ট'),
        ],
      ),
    );
  }

  // ===================== ১. ড্যাশবোর্ড ট্যাব =====================
  Widget _buildDashboardTab() {
    final now = DateTime.now();
    final monthTitle =
        '${getMonthNameBn(now.month)} ${toBnDigits(now.year.toString())}';

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // মূল ব্যালেন্স কার্ড
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF065F46), Color(0xFF047857)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))
              ],
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('মোট বর্তমান তহবিল',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 4),
                Text(formatBDT(_summary.totalBalance),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.payments_outlined,
                                    color: Colors.amberAccent, size: 16),
                                SizedBox(width: 5),
                                Text('হাতে নগদ',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(formatBDT(_summary.cashInHand),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.account_balance_outlined,
                                    color: Colors.lightBlueAccent, size: 16),
                                SizedBox(width: 5),
                                Text('ব্যাংকে আছে',
                                    style: TextStyle(
                                        color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(formatBDT(_summary.bankBalance),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ৩টি দ্রুত অ্যাকশন বাটন
          Row(
            children: [
              Expanded(
                child: _quickActionBtn(
                  label: '+ আয় এন্ট্রি',
                  color: const Color(0xFF15803D),
                  icon: Icons.add_circle_outline,
                  onTap: () => _openTransactionSheet(initialType: 'income'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionBtn(
                  label: '- ব্যয় এন্ট্রি',
                  color: const Color(0xFFB91C1C),
                  icon: Icons.remove_circle_outline,
                  onTap: () => _openTransactionSheet(initialType: 'expense'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionBtn(
                  label: 'ব্যাংক লেনদেন',
                  color: const Color(0xFF1D4ED8),
                  icon: Icons.swap_horiz,
                  onTap: () => _openTransactionSheet(initialType: 'transfer'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // চলতি মাসের সামারি কার্ড
          Card(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('চলতি মাস ($monthTitle)',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('মোট আয়',
                                style: TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                            Text(formatBDT(_summary.monthIncome),
                                style: const TextStyle(
                                    color: Color(0xFF15803D),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17)),
                          ],
                        ),
                      ),
                      Container(
                          width: 1, height: 34, color: Colors.grey.shade300),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('মোট ব্যয়',
                                style: TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                            Text(formatBDT(_summary.monthExpense),
                                style: const TextStyle(
                                    color: Color(0xFFB91C1C),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // সাম্প্রতিক লেনদেন
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('সর্বশেষ লেনদেনসমূহ',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              TextButton(
                onPressed: () => setState(() => _currentIndex = 1),
                child: const Text('সব দেখুন'),
              ),
            ],
          ),
          if (_recentTx.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                  child: Text('এখনো কোনো হিসাব এন্ট্রি দেওয়া হয়নি।',
                      style: TextStyle(color: Colors.grey))),
            )
          else
            ..._recentTx.map(_buildTxTile),
        ],
      ),
    );
  }

  Widget _quickActionBtn({
    required String label,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 1,
      ),
      onPressed: onTap,
      child: Column(
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ===================== ২. হিসাব (লেজার) ট্যাব =====================
  Widget _buildLedgerTab() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left)),
                  Text(
                    '${getMonthNameBn(_selectedMonth.month)} ${toBnDigits(_selectedMonth.year.toString())}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right)),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('সব', 'all'),
                    const SizedBox(width: 6),
                    _filterChip('আয়', 'income'),
                    const SizedBox(width: 6),
                    _filterChip('ব্যয়', 'expense'),
                    const SizedBox(width: 6),
                    _filterChip('ব্যাংক লেনদেন', 'transfer'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _monthTx.isEmpty
              ? const Center(
                  child: Text('এই মাসে কোনো লেনদেন পাওয়া যায়নি।',
                      style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _monthTx.length,
                  itemBuilder: (_, i) => _buildTxTile(_monthTx[i]),
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String val) {
    final selected = _txFilter == val;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _txFilter = val);
        _refreshData();
      },
    );
  }

  Widget _buildTxTile(TransactionModel tx) {
    Color color = const Color(0xFF15803D);
    IconData icon = Icons.arrow_downward;
    String prefix = '+ ';

    if (tx.type == 'expense') {
      color = const Color(0xFFB91C1C);
      icon = Icons.arrow_upward;
      prefix = '- ';
    } else if (tx.type == 'transfer') {
      color = const Color(0xFF1D4ED8);
      icon = Icons.swap_horiz;
      prefix = '';
    }

    final modeText = tx.type == 'transfer'
        ? (tx.transferType == 'bank_to_cash'
            ? 'ব্যাংক → নগদ'
            : 'নগদ → ব্যাংক')
        : (tx.paymentMode == 'cash' ? 'নগদ' : 'ব্যাংক');

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade200)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withAlpha(25),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(tx.categoryTitle,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(
          '${formatDateBn(tx.date)} • $modeText${tx.note.isNotEmpty ? ' • ${tx.note}' : ''}',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        trailing: Text(
          '$prefix${formatBDT(tx.amount)}',
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        onTap: () => _openTransactionSheet(existingTx: tx),
        onLongPress: () => _confirmDeleteTx(tx),
      ),
    );
  }

  // ===================== ৩. দাতা ও প্রজেক্ট ট্যাব =====================
  Widget _buildDonorsAndProjectsTab() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: Color(0xFF065F46),
              indicatorColor: Color(0xFF065F46),
              tabs: [
                Tab(text: 'নিয়মিত দাতা ও চাঁদা'),
                Tab(text: 'উন্নয়ন প্রজেক্ট'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildDonorsView(),
                _buildProjectsView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDonorsView() {
    final monthName =
        '${getMonthNameBn(_selectedMonth.month)} ${toBnDigits(_selectedMonth.year.toString())}';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left)),
                  Text(monthName,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _openAddDonorDialog,
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text('দাতা যোগ'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _donors.isEmpty
              ? const Center(
                  child: Text('কোনো নিয়মিত দাতা যোগ করা হয়নি।',
                      style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _donors.length,
                  itemBuilder: (_, i) {
                    final d = _donors[i];
                    final isPaid = _paidDonorIds.contains(d.id);
                    return Card(
                      color: Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isPaid
                              ? Colors.green.shade100
                              : Colors.red.shade100,
                          child: Icon(
                            isPaid ? Icons.check : Icons.schedule,
                            color: isPaid ? Colors.green : Colors.red,
                          ),
                        ),
                        title: Text(d.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            'মাসিক: ${formatBDT(d.monthlyAmount)} • ${d.defaultCategory}'),
                        trailing: isPaid
                            ? const Chip(
                                label: Text('পরিশোধিত',
                                    style: TextStyle(
                                        color: Colors.green, fontSize: 11)),
                                backgroundColor: Color(0xFFDCFCE7),
                              )
                            : ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF065F46),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _collectDonorPayment(d),
                                child: const Text('জমা নিন'),
                              ),
                        onLongPress: () async {
                          if (d.id != null) {
                            await DBHelper.instance.deleteDonor(d.id!);
                            _refreshData();
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildProjectsView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('উন্নয়ন কাজের তালিকা',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ElevatedButton.icon(
                onPressed: _openAddProjectDialog,
                icon: const Icon(Icons.add_business, size: 18),
                label: const Text('নতুন প্রজেক্ট'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _projects.isEmpty
              ? const Center(
                  child: Text('কোনো প্রজেক্ট যোগ করা হয়নি।',
                      style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _projects.length,
                  itemBuilder: (_, i) {
                    final p = _projects[i];
                    final total = _projectTotals[p.id] ?? 0;
                    final ongoing = p.status == 'ongoing';
                    return Card(
                      color: Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200)),
                      child: ListTile(
                        title: Text(p.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            'অবস্থা: ${ongoing ? 'চলমান' : 'সমাপ্ত'} • শুরু: ${formatDateBn(p.createdAt)}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('মোট খরচ',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey)),
                            Text(formatBDT(total),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFB91C1C))),
                          ],
                        ),
                        onTap: () => _showProjectDetails(p),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ===================== ৪. রিপোর্ট ও সেটিংস ট্যাব =====================
  Widget _buildReportsAndSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200)),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf,
                    color: Color(0xFF065F46)),
                title: const Text('মাসিক PDF রিপোর্ট তৈরি করুন',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${getMonthNameBn(_selectedMonth.month)} ${toBnDigits(_selectedMonth.year.toString())} - এর ছক আকারে প্রিন্ট'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final txs = await DBHelper.instance
                      .getTransactions(yearMonth: _yearMonthStr);
                  final summary = await DBHelper.instance
                      .getBalanceSummary(_yearMonthStr);
                  if (_settings != null) {
                    await PdfReportHelper.generateAndPrintReport(
                      title:
                          'মাসিক হিসাব রিপোর্ট — ${getMonthNameBn(_selectedMonth.month)} ${toBnDigits(_selectedMonth.year.toString())}',
                      settings: _settings!,
                      balanceSummary: summary,
                      transactions: txs,
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading:
                    const Icon(Icons.calendar_month, color: Color(0xFFD97706)),
                title: const Text('বাৎসরিক PDF রিপোর্ট তৈরি করুন',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${toBnDigits(_selectedMonth.year.toString())} সালের পূর্ণাঙ্গ আয়-ব্যয় রিপোর্ট'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final yr = _selectedMonth.year.toString();
                  final txs =
                      await DBHelper.instance.getTransactions(year: yr);
                  final summary = await DBHelper.instance
                      .getBalanceSummary(_yearMonthStr);
                  if (_settings != null) {
                    await PdfReportHelper.generateAndPrintReport(
                      title: 'বাৎসরিক হিসাব রিপোর্ট — ${toBnDigits(yr)} ইং',
                      settings: _settings!,
                      balanceSummary: summary,
                      transactions: txs,
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200)),
          child: Column(
            children: [
              ListTile(
                leading:
                    const Icon(Icons.calculate, color: Color(0xFF1D4ED8)),
                title: const Text('জুমার বাটি / দানবাক্স নোট কাউন্টার'),
                subtitle: const Text('নোট গুনে সরাসরি আয়ে যোগ করুন'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: _openNoteCounterDialog,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.category, color: Color(0xFF065F46)),
                title: const Text('আয়-ব্যয়ের খাত ম্যানেজমেন্ট'),
                subtitle: const Text('নতুন খাত যোগ বা পরিবর্তন করুন'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: _openCategoryManager,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.settings, color: Colors.black87),
                title: const Text('মসজিদের নাম ও ওপেনিং ব্যালেন্স সেটিংস'),
                subtitle: Text(
                    'শুরুর ক্যাশ: ${formatBDT(_settings?.openingCash ?? 0)} | ব্যাংক: ${formatBDT(_settings?.openingBank ?? 0)}'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: _openSettingsDialog,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===================== ডায়ালগ ও এন্ট্রি শিটসমূহ =====================

  Future<void> _openTransactionSheet(
      {String initialType = 'income', TransactionModel? existingTx}) async {
    String type = existingTx?.type ?? initialType;
    String paymentMode = existingTx?.paymentMode ?? 'cash';
    String transferType = existingTx?.transferType ?? 'bank_to_cash';
    DateTime selectedDate = existingTx != null
        ? DateTime.parse(existingTx.date)
        : DateTime.now();

    final amountCtrl = TextEditingController(
        text: existingTx != null ? existingTx.amount.toStringAsFixed(0) : '');
    final noteCtrl = TextEditingController(text: existingTx?.note ?? '');

    List<CategoryModel> incomeCats =
        await DBHelper.instance.getCategories('income');
    List<CategoryModel> expenseCats =
        await DBHelper.instance.getCategories('expense');

    String selectedCategory = existingTx?.categoryTitle ??
        (type == 'income'
            ? (incomeCats.isNotEmpty ? incomeCats.first.title : 'বিবিধ আয়')
            : (expenseCats.isNotEmpty
                ? expenseCats.first.title
                : 'মসজিদের খুচরা খরচ'));

    int? selectedProjectId = existingTx?.projectId;

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final activeCats = type == 'income' ? incomeCats : expenseCats;
            if (type != 'transfer' &&
                !activeCats.any((c) => c.title == selectedCategory) &&
                activeCats.isNotEmpty) {
              selectedCategory = activeCats.first.title;
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existingTx == null
                          ? 'নতুন হিসাব এন্ট্রি'
                          : 'হিসাব পরিবর্তন করুন',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'income', label: Text('আয়')),
                        ButtonSegment(value: 'expense', label: Text('ব্যয়')),
                        ButtonSegment(
                            value: 'transfer', label: Text('ব্যাংক/ক্যাশ')),
                      ],
                      selected: {type},
                      onSelectionChanged: (val) {
                        setModalState(() {
                          type = val.first;
                          if (type == 'income' && incomeCats.isNotEmpty) {
                            selectedCategory = incomeCats.first.title;
                          } else if (type == 'expense' &&
                              expenseCats.isNotEmpty) {
                            selectedCategory = expenseCats.first.title;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(formatDateBn(
                                selectedDate.toIso8601String().split('T')[0])),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setModalState(() => selectedDate = picked);
                              }
                            },
                          ),
                        ),
                        if (type != 'transfer') ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: paymentMode,
                              decoration: const InputDecoration(
                                labelText: 'মাধ্যম',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                              ),
                              items: const [
                                DropdownMenuItem(
                                    value: 'cash', child: Text('নগদ (ক্যাশ)')),
                                DropdownMenuItem(
                                    value: 'bank', child: Text('ব্যাংক')),
                              ],
                              onChanged: (v) =>
                                  setModalState(() => paymentMode = v!),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (type == 'transfer')
                      DropdownButtonFormField<String>(
                        value: transferType,
                        decoration: const InputDecoration(
                            labelText: 'লেনদেনের ধরন',
                            border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(
                              value: 'bank_to_cash',
                              child: Text('ব্যাংক থেকে উত্তোলন (ক্যাশে আনা)')),
                          DropdownMenuItem(
                              value: 'cash_to_bank',
                              child: Text('ব্যাংকে জমা (ক্যাশ থেকে দেওয়া)')),
                        ],
                        onChanged: (v) =>
                            setModalState(() => transferType = v!),
                      )
                    else
                      DropdownButtonFormField<String>(
                        value: selectedCategory,
                        decoration: const InputDecoration(
                            labelText: 'খাত নির্বাচন করুন',
                            border: OutlineInputBorder()),
                        items: activeCats
                            .map((c) => DropdownMenuItem(
                                value: c.title, child: Text(c.title)))
                            .toList(),
                        onChanged: (v) =>
                            setModalState(() => selectedCategory = v!),
                      ),
                    if (type == 'expense' && _projects.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int?>(
                        value: selectedProjectId,
                        decoration: const InputDecoration(
                            labelText: 'উন্নয়ন প্রজেক্ট (ঐচ্ছিক)',
                            border: OutlineInputBorder()),
                        items: [
                          const DropdownMenuItem<int?>(
                              value: null, child: Text('কোনো প্রজেক্ট নয়')),
                          ..._projects.map((p) => DropdownMenuItem<int?>(
                              value: p.id, child: Text(p.title))),
                        ],
                        onChanged: (v) =>
                            setModalState(() => selectedProjectId = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'টাকার পরিমাণ (৳)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.attach_money),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'বিস্তারিত বিবরণ (ঐচ্ছিক)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.note_alt_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (existingTx != null) ...[
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red),
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _confirmDeleteTx(existingTx);
                            },
                            child: const Text('মুছুন'),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF065F46),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () async {
                              final amt = double.tryParse(amountCtrl.text.trim());
                              if (amt == null || amt <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('সঠিক টাকার পরিমাণ লিখুন')));
                                return;
                              }
                              final dateStr = selectedDate
                                  .toIso8601String()
                                  .split('T')[0];

                              final tx = TransactionModel(
                                id: existingTx?.id,
                                date: dateStr,
                                type: type,
                                paymentMode:
                                    type == 'transfer' ? 'cash' : paymentMode,
                                transferType:
                                    type == 'transfer' ? transferType : null,
                                categoryTitle: type == 'transfer'
                                    ? (transferType == 'bank_to_cash'
                                        ? 'ব্যাংক উত্তোলন'
                                        : 'ব্যাংকে জমা')
                                    : selectedCategory,
                                amount: amt,
                                note: noteCtrl.text.trim(),
                                donorId: existingTx?.donorId,
                                billingMonth: existingTx?.billingMonth,
                                projectId:
                                    type == 'expense' ? selectedProjectId : null,
                              );

                              if (existingTx == null) {
                                await DBHelper.instance.insertTransaction(tx);
                              } else {
                                await DBHelper.instance.updateTransaction(tx);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              _refreshData();
                            },
                            child: const Text('সংরক্ষণ করুন',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteTx(TransactionModel tx) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('লেনদেন মুছবেন?'),
        content: Text(
            '${tx.categoryTitle} (${formatBDT(tx.amount)}) হিসাব থেকে স্থায়ীভাবে মুছে যাবে।'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('না')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('হ্যাঁ, মুছুন',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true && tx.id != null) {
      await DBHelper.instance.deleteTransaction(tx.id!);
      _refreshData();
    }
  }

  // --- নোট কাউন্টার ডায়ালগ ---
  Future<void> _openNoteCounterDialog() async {
    final notes = [1000, 500, 200, 100, 50, 20, 10, 5, 2];
    final controllers = {for (var n in notes) n: TextEditingController()};
    String targetCategory = 'জুমার বাটি';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          double total = 0;
          for (final n in notes) {
            final count = int.tryParse(controllers[n]!.text) ?? 0;
            total += n * count;
          }

          return AlertDialog(
            title: const Text('বাটি ও দানবাক্স কাউন্টার'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: targetCategory,
                      decoration: const InputDecoration(
                          labelText: 'খাত', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(
                            value: 'জুমার বাটি', child: Text('জুমার বাটি')),
                        DropdownMenuItem(
                            value: 'দানবাক্স', child: Text('দানবাক্স')),
                      ],
                      onChanged: (v) => setDlgState(() => targetCategory = v!),
                    ),
                    const SizedBox(height: 10),
                    ...notes.map((n) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              SizedBox(
                                  width: 70,
                                  child: Text('${toBnDigits(n.toString())} ৳ x',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold))),
                              Expanded(
                                child: TextField(
                                  controller: controllers[n],
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      isDense: true,
                                      hintText: 'কয়টি',
                                      border: OutlineInputBorder()),
                                  onChanged: (_) => setDlgState(() {}),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 85,
                                child: Text(
                                  formatBDT((n *
                                          (int.tryParse(controllers[n]!.text) ??
                                              0))
                                      .toDouble()),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        )),
                    const Divider(),
                    Text('মোট = ${formatBDT(total)}',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF065F46))),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('বাতিল')),
              ElevatedButton(
                onPressed: total <= 0
                    ? null
                    : () async {
                        final today =
                            DateTime.now().toIso8601String().split('T')[0];
                        await DBHelper.instance.insertTransaction(
                          TransactionModel(
                            date: today,
                            type: 'income',
                            paymentMode: 'cash',
                            categoryTitle: targetCategory,
                            amount: total,
                            note: 'নোট কাউন্টার থেকে এন্ট্রি',
                          ),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        _refreshData();
                      },
                child: const Text('আয়ে সেভ করুন'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- দাতা যোগ ও পেমেন্ট নেওয়া ---
  Future<void> _openAddDonorDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    String selectedCat = 'মাসিক চাঁদা';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন নিয়মিত দাতা'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'দাতার নাম', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'মোবাইল নম্বর',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'নির্ধারিত মাসিক টাকা',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: selectedCat,
                decoration: const InputDecoration(
                    labelText: 'খাত', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(
                      value: 'মাসিক চাঁদা', child: Text('মাসিক চাঁদা')),
                  DropdownMenuItem(
                      value: 'বিদ্যুৎ বিল অনুদান',
                      child: Text('বিদ্যুৎ বিল অনুদান')),
                  DropdownMenuItem(
                      value: 'ব্যক্তিগত অনুদান',
                      child: Text('ব্যক্তিগত অনুদান')),
                ],
                onChanged: (v) => selectedCat = v!,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (nameCtrl.text.trim().isEmpty || amt <= 0) return;
              await DBHelper.instance.insertDonor(DonorModel(
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
                monthlyAmount: amt,
                defaultCategory: selectedCat,
              ));
              if (ctx.mounted) Navigator.pop(ctx);
              _refreshData();
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
  }

  Future<void> _collectDonorPayment(DonorModel donor) async {
    final today = DateTime.now().toIso8601String().split('T')[0];
    final monthName =
        '${getMonthNameBn(_selectedMonth.month)} ${toBnDigits(_selectedMonth.year.toString())}';

    await DBHelper.instance.insertTransaction(TransactionModel(
      date: today,
      type: 'income',
      paymentMode: 'cash',
      categoryTitle: donor.defaultCategory,
      amount: donor.monthlyAmount,
      note: '${donor.name} ($monthName)',
      donorId: donor.id,
      billingMonth: _yearMonthStr,
    ));
    _refreshData();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('অনুদান গৃহীত হয়েছে'),
        content: Text(
            '${donor.name}-এর $monthName মাসের ${formatBDT(donor.monthlyAmount)} আয়ে যোগ হয়েছে। রসিদ পাঠাতে চান?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বন্ধ')),
          ElevatedButton.icon(
            icon: const Icon(Icons.share, size: 18),
            label: const Text('রসিদ শেয়ার (WhatsApp/SMS)'),
            onPressed: () {
              final msg =
                  'আসসালামু আলাইকুম ${donor.name},\n${_settings?.mosqueName ?? 'বায়তুন নূর জামে মসজিদ'}-এ আপনার $monthName মাসের ${formatBDT(donor.monthlyAmount)} (${donor.defaultCategory}) অনুদান গৃহীত হয়েছে।\nজাযাকাল্লাহু খাইরান।';
              Share.share(msg);
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  // --- প্রজেক্ট ---
  Future<void> _openAddProjectDialog() async {
    final titleCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন উন্নয়ন প্রজেক্ট'),
        content: TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
              labelText: 'কাজের নাম (যেমন: ওজুখানা টাইলস)',
              border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await DBHelper.instance.insertProject(ProjectModel(
                title: titleCtrl.text.trim(),
                status: 'ongoing',
                createdAt: DateTime.now().toIso8601String().split('T')[0],
              ));
              if (ctx.mounted) Navigator.pop(ctx);
              _refreshData();
            },
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
  }

  Future<void> _showProjectDetails(ProjectModel project) async {
    final txs = await DBHelper.instance.getProjectTransactions(project.id!);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                    child: Text(project.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold))),
                TextButton(
                  onPressed: () async {
                    await DBHelper.instance
                        .toggleProjectStatus(project.id!, project.status);
                    if (ctx.mounted) Navigator.pop(ctx);
                    _refreshData();
                  },
                  child: Text(project.status == 'ongoing'
                      ? 'সমাপ্ত করুন'
                      : 'পুনরায় চালু'),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: txs.isEmpty
                  ? const Center(child: Text('এই প্রজেক্টে এখনো কোনো খরচ নেই।'))
                  : ListView(children: txs.map(_buildTxTile).toList()),
            ),
          ],
        ),
      ),
    );
  }

  // --- সেটিংস ও খাত ম্যানেজমেন্ট ---
  Future<void> _openSettingsDialog() async {
    final nameCtrl =
        TextEditingController(text: _settings?.mosqueName ?? '');
    final cashCtrl = TextEditingController(
        text: (_settings?.openingCash ?? 0).toStringAsFixed(0));
    final bankCtrl = TextEditingController(
        text: (_settings?.openingBank ?? 0).toStringAsFixed(0));

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('মসজিদ ও শুরুর ব্যালেন্স'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'মসজিদের নাম',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: cashCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'শুরুর হাতে নগদ (Opening Cash)',
                      border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(
                  controller: bankCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'শুরুর ব্যাংক স্থিতি (Opening Bank)',
                      border: OutlineInputBorder())),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('বাতিল')),
          ElevatedButton(
            onPressed: () async {
              await DBHelper.instance.updateSettings(
                nameCtrl.text.trim(),
                double.tryParse(cashCtrl.text.trim()) ?? 0,
                double.tryParse(bankCtrl.text.trim()) ?? 0,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _refreshData();
            },
            child: const Text('আপডেট'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCategoryManager() async {
    final titleCtrl = TextEditingController();
    String catType = 'income';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => FutureBuilder<List<CategoryModel>>(
          future: DBHelper.instance.getCategories(catType),
          builder: (_, snap) {
            final cats = snap.data ?? [];
            return AlertDialog(
              title: const Text('আয়-ব্যয়ের খাত'),
              content: SizedBox(
                width: double.maxFinite,
                height: 340,
                child: Column(
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'income', label: Text('আয় খাত')),
                        ButtonSegment(
                            value: 'expense', label: Text('ব্যয় খাত')),
                      ],
                      selected: {catType},
                      onSelectionChanged: (v) =>
                          setDlg(() => catType = v.first),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: titleCtrl,
                            decoration: const InputDecoration(
                                hintText: 'নতুন খাতের নাম',
                                isDense: true,
                                border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () async {
                            if (titleCtrl.text.trim().isEmpty) return;
                            await DBHelper.instance.addCategory(
                                titleCtrl.text.trim(), catType);
                            titleCtrl.clear();
                            setDlg(() {});
                          },
                          child: const Text('যোগ'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: cats.length,
                        itemBuilder: (_, i) => ListTile(
                          dense: true,
                          title: Text(cats[i].title),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red, size: 18),
                            onPressed: () async {
                              await DBHelper.instance
                                  .deleteCategory(cats[i].id!);
                              setDlg(() {});
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('বন্ধ')),
              ],
            );
          },
        ),
      ),
    );
  }
}
