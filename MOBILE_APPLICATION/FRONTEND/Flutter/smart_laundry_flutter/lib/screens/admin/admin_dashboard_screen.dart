import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/session_service.dart';
import '../../theme/app_theme.dart';

// ─────────────────────────────────────────────
// Admin Dashboard — 5 tabs matching AdminDashboard.jsx
// ─────────────────────────────────────────────

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<dynamic> _orders = [];
  List<dynamic> _users = [];
  List<dynamic> _staffApplications = [];
  List<dynamic> _approvedStaff = [];
  double _adminWallet = 0.0;
  double _basePrice = 2.0;
  bool _loading = true;

  String? _adminUserId;
  int _pendingStaffCount = 0;

  // Payouts form
  String _selectedStaffId = '';
  final _transferAmountController = TextEditingController();

  // Settings form
  final _basePriceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _initAdmin();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _transferAmountController.dispose();
    _basePriceController.dispose();
    super.dispose();
  }

  Future<void> _initAdmin() async {
    _adminUserId = await SessionService.getUserId();
    await _fetchData();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getOrders(),
        ApiService.getUsers(),
        ApiService.getPricing(),
        ApiService.getWallet(_adminUserId ?? ''),
        ApiService.getStaffApplications(),
        ApiService.getUsers(), // second call for staff-only below
      ]);

      final orders = results[0] as List<dynamic>;
      final users = results[1] as List<dynamic>;
      final pricing = results[2] as Map<String, dynamic>;
      final wallet = results[3] as Map<String, dynamic>;
      final applications = results[4] as List<dynamic>;
      final allUsers = results[5] as List<dynamic>;

      if (!mounted) return;
      setState(() {
        _orders = orders;
        _users = users;
        _basePrice = (pricing['basePrice'] ?? 2.0).toDouble();
        _basePriceController.text = _basePrice.toStringAsFixed(2);
        _adminWallet = (wallet['walletBalance'] ?? 0.0).toDouble();
        _staffApplications = applications;
        _approvedStaff = allUsers
            .where((u) => u['role'] == 'staff' && u['status'] == 'approved')
            .toList();
        _pendingStaffCount =
            applications.where((s) => s['status'] == 'pending').length;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _showSnack('Failed to load data: $e');
      }
    }
  }

  void _showSnack(String msg, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red[700] : Colors.green[700],
    ));
  }

  // ── COMPUTED PROPERTIES ──────────────────────────────
  double get _grossRevenue => _orders.fold(0.0, (sum, o) {
        if (o['status'] == 'Delivered') {
          return sum + ((o['totalPrice'] ?? o['total_price'] ?? 0) as num).toDouble();
        }
        return sum;
      });

  int get _pendingOrders => _orders
      .where((o) => o['status'] != 'Delivered' && o['status'] != 'Rejected')
      .length;

  String _username(String? id) {
    if (id == null) return 'Unknown';
    final u = _users.firstWhere(
      (x) => x['userId'] == id || x['user_id'] == id,
      orElse: () => null,
    );
    return u?['name'] ?? 'Unknown';
  }

  // ── ACTIONS ──────────────────────────────────────────
  Future<void> _approveStaff(String staffId, String name) async {
    final confirm = await _confirm('Approve "$name" as Staff Member?\nAn email notification will be sent.');
    if (!confirm) return;
    try {
      await ApiService.approveStaff(staffId);
      _showSnack('$name approved successfully!', isError: false);
      _fetchData();
    } catch (e) {
      _showSnack('Failed to approve: $e');
    }
  }

  Future<void> _rejectStaff(String staffId, String name) async {
    final reason = await _promptReason('Rejection reason for "$name"');
    if (reason == null) return;
    try {
      await ApiService.rejectStaff(staffId, reason: reason);
      _showSnack('Application for $name rejected.', isError: false);
      _fetchData();
    } catch (e) {
      _showSnack('Failed to reject: $e');
    }
  }

  Future<void> _assignStaff(String orderId, String staffId) async {
    if (staffId.isEmpty) {
      _showSnack('Please select a staff member first');
      return;
    }
    try {
      await ApiService.updateOrderStatus(orderId, '', staffId: staffId);
      _showSnack('Staff assigned successfully!', isError: false);
      _fetchData();
    } catch (e) {
      _showSnack('Failed to assign: $e');
    }
  }

  Future<void> _transferFunds() async {
    if (_selectedStaffId.isEmpty) {
      _showSnack('Please select a staff member');
      return;
    }
    final amount = double.tryParse(_transferAmountController.text) ?? 0;
    if (amount <= 0) {
      _showSnack('Please enter a valid amount');
      return;
    }
    if (amount > _adminWallet) {
      _showSnack('Insufficient admin wallet balance');
      return;
    }
    try {
      await ApiService.transferWallet(_adminUserId ?? '', _selectedStaffId, amount);
      _showSnack('Transfer successful!', isError: false);
      _transferAmountController.clear();
      setState(() => _selectedStaffId = '');
      _fetchData();
    } catch (e) {
      _showSnack('Transfer failed: $e');
    }
  }

  Future<void> _updatePricing() async {
    final price = double.tryParse(_basePriceController.text) ?? 0;
    if (price <= 0) {
      _showSnack('Please enter a valid price');
      return;
    }
    try {
      await ApiService.updatePricing(price);
      _showSnack('Pricing updated successfully!', isError: false);
      _fetchData();
    } catch (e) {
      _showSnack('Failed to update pricing: $e');
    }
  }

  Future<bool> _confirm(String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Confirm Action', style: TextStyle(fontWeight: FontWeight.bold)),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<String?> _promptReason(String title) async {
    final controller = TextEditingController(
        text: 'Submitted photos or facility location criteria not met.');
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter rejection reason...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  // ── BUILD ────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Metric Cards ──
        if (!_loading) _buildMetricCards(),

        // ── Tab Bar ──
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: AppTheme.primary,
            unselectedLabelColor: AppTheme.textSecondary,
            indicatorColor: AppTheme.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            tabs: [
              const Tab(text: 'Orders'),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Staff Approvals'),
                    if (_pendingStaffCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.amber[700],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$_pendingStaffCount',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Tab(text: 'Payouts'),
              const Tab(text: 'Users'),
              const Tab(text: 'Settings'),
            ],
          ),
        ),

        // ── Tab Content ──
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOrdersTab(),
                    _buildStaffApprovalsTab(),
                    _buildPayoutsTab(),
                    _buildUsersTab(),
                    _buildSettingsTab(),
                  ],
                ),
        ),
      ],
    );
  }

  // ── METRIC CARDS ─────────────────────────────────────
  Widget _buildMetricCards() {
    return Container(
      color: AppTheme.background,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.6,
        children: [
          _metricCard(
            label: 'Total Orders',
            value: '${_orders.length}',
            sub: '$_pendingOrders active',
            icon: Icons.receipt_long,
            color: AppTheme.primary,
          ),
          _metricCard(
            label: 'Gross Revenue',
            value: '₹${_grossRevenue.toStringAsFixed(0)}',
            sub: 'Delivered orders',
            icon: Icons.trending_up,
            color: const Color(0xFF10B981),
          ),
          GestureDetector(
            onTap: () => _tabController.animateTo(1),
            child: _metricCard(
              label: 'Staff Approvals',
              value: '$_pendingStaffCount',
              sub: _pendingStaffCount > 0 ? 'Requires Action →' : 'All reviewed',
              icon: Icons.how_to_reg,
              color: _pendingStaffCount > 0 ? Colors.amber[700]! : const Color(0xFF10B981),
            ),
          ),
          _metricCard(
            label: 'Admin Escrow',
            value: '₹${_adminWallet.toStringAsFixed(0)}',
            sub: 'Available for payouts',
            icon: Icons.account_balance_wallet,
            color: const Color(0xFF6366F1),
          ),
        ],
      ),
    );
  }

  Widget _metricCard({
    required String label,
    required String value,
    required String sub,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 16, color: color),
              ),
            ],
          ),
          const Spacer(),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          Text(sub, style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
        ],
      ),
    );
  }

  // ── TAB 1: ORDERS ─────────────────────────────────────
  Widget _buildOrdersTab() {
    // Service analytics
    final servicesData = [
      {'name': 'Wash & Fold', 'count': _orders.where((o) => (o['serviceType'] ?? o['service_type']) == 'Wash & Fold').length},
      {'name': 'Dry Clean', 'count': _orders.where((o) => (o['serviceType'] ?? o['service_type']) == 'Dry Clean').length},
      {'name': 'Ironing', 'count': _orders.where((o) => (o['serviceType'] ?? o['service_type']) == 'Ironing').length},
    ];
    final maxCount = servicesData.map((s) => s['count'] as int).fold(1, (a, b) => a > b ? a : b);



    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        padding: const EdgeInsets.all(0),
        children: [
          // Analytics
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Service Analytics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textSecondary)),
                const SizedBox(height: 12),
                ...servicesData.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 80,
                            child: Text(s['name'] as String, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: maxCount > 0 ? (s['count'] as int) / maxCount : 0,
                                backgroundColor: const Color(0xFFE5E7EB),
                                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                                minHeight: 10,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 24,
                            child: Text('${s['count']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const Divider(height: 1),

          // Orders list
          if (_orders.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No orders yet.', style: TextStyle(color: AppTheme.textSecondary))),
            )
          else
            ..._orders.map((order) {
              final orderId = (order['orderId'] ?? order['order_id'] ?? '') as String;
              final staffId = (order['assignedStaffId'] ?? order['assigned_staff_id']) as String?;
              final status = (order['status'] ?? 'Pending') as String;
              final price = ((order['totalPrice'] ?? order['total_price'] ?? 0) as num).toDouble();
              final customerName = (order['customerName'] ?? _username(order['userId'] ?? order['user_id'])) as String;
              final serviceType = (order['serviceType'] ?? order['service_type'] ?? '') as String;
              final fabricType = (order['fabricType'] ?? order['fabric_type'] ?? '') as String;

              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('#${orderId.length > 8 ? orderId.substring(0, 8) : orderId}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(customerName,
                                style: const TextStyle(color: AppTheme.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        _statusChip(status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('$serviceType • $fabricType',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    const SizedBox(height: 4),
                    Text('₹${price.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimary)),
                    const SizedBox(height: 8),
                    // Staff assignment
                    if (staffId != null && staffId.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.how_to_reg, size: 14, color: Color(0xFF10B981)),
                          const SizedBox(width: 4),
                          Text(_username(staffId),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                        ],
                      )
                    else if (status == 'Pending')
                      _AssignStaffWidget(
                        approvedStaff: _approvedStaff,
                        onAssign: (sid) => _assignStaff(orderId, sid),
                      )
                    else
                      const Text('Unassigned', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontStyle: FontStyle.italic)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // ── TAB 2: STAFF APPROVALS ────────────────────────────
  Widget _buildStaffApprovalsTab() {
    String filter = 'all';

    return StatefulBuilder(builder: (ctx, setLocal) {
      final filtered = _staffApplications.where((s) {
        if (filter == 'all') return true;
        return s['status'] == filter;
      }).toList();

      return RefreshIndicator(
        onRefresh: _fetchData,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in [
                    {'key': 'all', 'label': 'All'},
                    {'key': 'pending', 'label': 'Pending ($_pendingStaffCount)'},
                    {'key': 'approved', 'label': 'Approved'},
                    {'key': 'rejected', 'label': 'Rejected'},
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(f['label']!),
                        selected: filter == f['key'],
                        onSelected: (_) => setLocal(() => filter = f['key']!),
                        selectedColor: AppTheme.primary.withOpacity(0.15),
                        checkmarkColor: AppTheme.primary,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: filter == f['key'] ? AppTheme.primary : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No staff applications found.', style: TextStyle(color: AppTheme.textSecondary)),
                ),
              )
            else
              ...filtered.map((staff) => _StaffApplicationCard(
                    staff: staff,
                    onApprove: () => _approveStaff(staff['userId'] ?? '', staff['name'] ?? ''),
                    onReject: () => _rejectStaff(staff['userId'] ?? '', staff['name'] ?? ''),
                  )),
          ],
        ),
      );
    });
  }

  // ── TAB 3: PAYOUTS ────────────────────────────────────
  Widget _buildPayoutsTab() {
    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Admin wallet banner
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF4F46E5)]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet, color: Colors.white, size: 36),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Admin Escrow Wallet', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Text('₹${_adminWallet.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                    const Text('Available for Staff Payouts', style: TextStyle(color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Transfer form
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Execute Transfer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 14),
                const Text('Select Approved Staff Member', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _selectedStaffId.isEmpty ? null : _selectedStaffId,
                  hint: const Text('-- Choose a staff partner --'),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  items: _approvedStaff.map<DropdownMenuItem<String>>((s) {
                    final wallet = ((s['walletBalance'] ?? 0) as num).toDouble();
                    return DropdownMenuItem(
                      value: (s['userId'] ?? '') as String,
                      child: Text('${s['name']} (₹${wallet.toStringAsFixed(2)})'),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _selectedStaffId = v ?? ''),
                ),
                const SizedBox(height: 12),
                const Text('Transfer Amount (₹)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: _transferAmountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    hintText: '0.00',
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _transferFunds,
                    icon: const Icon(Icons.send),
                    label: const Text('Send Funds'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Approved staff directory
          const Text('Approved Staff Directory', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          if (_approvedStaff.isEmpty)
            const Text('No approved staff members found.', style: TextStyle(color: AppTheme.textSecondary))
          else
            ..._approvedStaff.map((s) {
              final wallet = ((s['walletBalance'] ?? 0) as num).toDouble();
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppTheme.primary.withOpacity(0.1),
                      child: Text(
                        (s['name'] as String? ?? 'S').substring(0, 1).toUpperCase(),
                        style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(s['email'] ?? '', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Wallet', style: TextStyle(fontSize: 10, color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
                        Text('₹${wallet.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF6366F1))),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // ── TAB 4: USER DIRECTORY ─────────────────────────────
  Widget _buildUsersTab() {
    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _users.length,
        itemBuilder: (ctx, i) {
          final u = _users[i];
          final role = (u['role'] ?? 'customer') as String;
          final status = (u['status'] ?? 'approved') as String;
          final wallet = ((u['walletBalance'] ?? 0) as num).toDouble();

          Color roleColor;
          if (role == 'admin') {
            roleColor = const Color(0xFF7C3AED);
          } else if (role == 'staff') {
            roleColor = const Color(0xFF6366F1);
          } else {
            roleColor = AppTheme.textSecondary;
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: roleColor.withOpacity(0.12),
                  child: Text(
                    (u['name'] as String? ?? '?').substring(0, 1).toUpperCase(),
                    style: TextStyle(color: roleColor, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Text('${u['email'] ?? ''} • ${u['phone'] ?? ''}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _roleChip(role, roleColor),
                          if (role == 'staff') ...[
                            const SizedBox(width: 4),
                            _statusSmallChip(status),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Wallet', style: TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
                    Text('₹${wallet.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF10B981), fontSize: 13)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── TAB 5: SETTINGS ──────────────────────────────────
  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.settings, color: AppTheme.primary),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pricing Configuration', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('Update global pricing settings', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text('Base Price per Item/Kg (₹)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: _basePriceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  hintText: '2.00',
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Pricing Multipliers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primary)),
                    const SizedBox(height: 4),
                    const Text('• Wash & Fold: 1.0× base', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    const Text('• Ironing: 1.5× base', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    const Text('• Dry Clean: 2.0× base', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                    const Text('• Silk / Wool fabric: +1.5× (stacks)', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _updatePricing,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Save Pricing Configuration', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── HELPER WIDGETS ────────────────────────────────────
  Widget _statusChip(String status) {
    Color bg;
    Color fg;
    switch (status) {
      case 'Pending':
        bg = const Color(0xFFFFF7ED); fg = const Color(0xFFC2410C); break;
      case 'Picked Up':
        bg = const Color(0xFFEFF6FF); fg = const Color(0xFF1D4ED8); break;
      case 'Washing':
        bg = const Color(0xFFEEF2FF); fg = const Color(0xFF4338CA); break;
      case 'Drying':
        bg = const Color(0xFFF5F3FF); fg = const Color(0xFF6D28D9); break;
      case 'Delivered':
        bg = const Color(0xFFF0FDF4); fg = const Color(0xFF15803D); break;
      case 'Rejected':
        bg = const Color(0xFFFEF2F2); fg = const Color(0xFFB91C1C); break;
      default:
        bg = const Color(0xFFF3F4F6); fg = const Color(0xFF374151); break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _roleChip(String role, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(role.toUpperCase(), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }

  Widget _statusSmallChip(String status) {
    final isApproved = status == 'approved';
    final isRejected = status == 'rejected';
    Color bg = isApproved
        ? const Color(0xFFF0FDF4)
        : isRejected
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFFFFBEB);
    Color fg = isApproved
        ? const Color(0xFF15803D)
        : isRejected
            ? const Color(0xFFB91C1C)
            : const Color(0xFFB45309);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(status, style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

// ─────────────────────────────────────────────
// Staff Application Card Widget
// ─────────────────────────────────────────────
class _StaffApplicationCard extends StatelessWidget {
  final dynamic staff;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _StaffApplicationCard({
    required this.staff,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final name = (staff['name'] ?? '') as String;
    final email = (staff['email'] ?? '') as String;
    final phone = (staff['phone'] ?? '') as String;
    final status = (staff['status'] ?? 'pending') as String;
    final location = (staff['locationDetails'] ?? staff['address'] ?? 'Not specified') as String;
    final rejectionReason = (staff['rejectionReason'] ?? '') as String;

    Color borderColor;
    Color bgColor;
    switch (status) {
      case 'pending':
        borderColor = Colors.amber[300]!; bgColor = const Color(0xFFFFFBEB); break;
      case 'approved':
        borderColor = const Color(0xFFBBF7D0); bgColor = Colors.white; break;
      default:
        borderColor = const Color(0xFFE5E7EB); bgColor = const Color(0xFFF9FAFB); break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.primary.withOpacity(0.1),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'S',
                  style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadge(status: status),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('$email • $phone',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Location
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.red),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Facility Location:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                      Text(location, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Rejection reason
          if (rejectionReason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text('Rejection: $rejectionReason',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626))),
            ),
          ],

          const SizedBox(height: 12),
          // Action buttons
          Row(
            children: [
              if (status != 'approved')
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onApprove,
                    icon: const Icon(Icons.check_circle, size: 16),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              if (status != 'approved' && status != 'rejected')
                const SizedBox(width: 8),
              if (status != 'rejected')
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.cancel, size: 16, color: Color(0xFFDC2626)),
                    label: const Text('Reject', style: TextStyle(color: Color(0xFFDC2626))),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      backgroundColor: const Color(0xFFFFF5F5),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label;
    switch (status) {
      case 'pending':
        bg = const Color(0xFFFEF3C7); fg = const Color(0xFFB45309); label = 'Pending'; break;
      case 'approved':
        bg = const Color(0xFFDCFCE7); fg = const Color(0xFF15803D); label = 'Approved'; break;
      case 'rejected':
        bg = const Color(0xFFFEE2E2); fg = const Color(0xFFB91C1C); label = 'Rejected'; break;
      default:
        bg = const Color(0xFFF3F4F6); fg = const Color(0xFF374151); label = status; break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

// ─────────────────────────────────────────────
// Assign Staff Widget (stateful sub-widget)
// ─────────────────────────────────────────────
class _AssignStaffWidget extends StatefulWidget {
  final List<dynamic> approvedStaff;
  final void Function(String staffId) onAssign;

  const _AssignStaffWidget({required this.approvedStaff, required this.onAssign});

  @override
  State<_AssignStaffWidget> createState() => _AssignStaffWidgetState();
}

class _AssignStaffWidgetState extends State<_AssignStaffWidget> {
  String _selectedStaffId = '';

  @override
  Widget build(BuildContext context) {
    if (widget.approvedStaff.isEmpty) {
      return const Text('No approved staff available', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary));
    }
    return Row(
      children: [
        Expanded(
          child: DropdownButton<String>(
            value: _selectedStaffId.isEmpty ? null : _selectedStaffId,
            hint: const Text('Select Staff', style: TextStyle(fontSize: 12)),
            isDense: true,
            isExpanded: true,
            items: widget.approvedStaff.map<DropdownMenuItem<String>>((s) {
              return DropdownMenuItem(
                value: (s['userId'] ?? '') as String,
                child: Text(s['name'] ?? '', style: const TextStyle(fontSize: 12)),
              );
            }).toList(),
            onChanged: (v) => setState(() => _selectedStaffId = v ?? ''),
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          onPressed: _selectedStaffId.isEmpty ? null : () => widget.onAssign(_selectedStaffId),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          child: const Text('Assign'),
        ),
      ],
    );
  }
}
