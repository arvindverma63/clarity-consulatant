<?php
/**
 * Clarity Executive Admin & Active User/Call Monitor
 */

require_once __DIR__ . '/auth_check.php';
requireAdmin();

$adminName  = $_SESSION['admin_name'] ?? 'Administrator';
$adminEmail = $_SESSION['admin_email'] ?? 'admin@clarity.com';
?>
<!DOCTYPE html>
<html lang="en" class="dark">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • Live Operations & User Activity Monitor</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@300;400;500;700;900&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <style>
        body { font-family: 'Roboto', sans-serif; }
        @keyframes pulse-ring {
            0% { transform: scale(0.95); opacity: 0.8; }
            50% { transform: scale(1.15); opacity: 0.3; }
            100% { transform: scale(0.95); opacity: 0.8; }
        }
        .pulse-live {
            animation: pulse-ring 2s infinite ease-in-out;
        }
    </style>
</head>
<body class="bg-slate-950 text-slate-100 min-h-screen flex flex-col selection:bg-emerald-500 selection:text-white">

    <!-- Top Navigation Header -->
    <header class="bg-slate-900/90 backdrop-blur-md border-b border-slate-800 sticky top-0 z-50">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
            <!-- Brand -->
            <div class="flex items-center gap-3">
                <div class="w-10 h-10 rounded-xl bg-gradient-to-tr from-emerald-600 to-teal-400 flex items-center justify-center shadow-lg shadow-emerald-500/20 border border-emerald-400/30">
                    <i class="fa-solid fa-tower-broadcast text-white text-lg"></i>
                </div>
                <div>
                    <div class="flex items-center gap-2">
                        <span class="font-black text-lg tracking-wider text-white">CLARITY</span>
                        <span class="px-2 py-0.5 text-[10px] font-black tracking-widest uppercase bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 rounded-md">Operations Monitor</span>
                    </div>
                    <p class="text-[11px] text-slate-400">Hostinger Cloud Real-Time Engine</p>
                </div>
            </div>

            <!-- Controls & Admin Info -->
            <div class="flex items-center gap-4">
                <!-- Auto-Refresh Toggle -->
                <div class="hidden sm:flex items-center gap-2 bg-slate-950/80 px-3 py-1.5 rounded-xl border border-slate-800 text-xs">
                    <span id="livePulseDot" class="w-2.5 h-2.5 rounded-full bg-emerald-500 pulse-live"></span>
                    <span class="text-slate-300 font-medium">Live Sync:</span>
                    <button id="toggleRefreshBtn" onclick="toggleAutoRefresh()" class="font-bold text-emerald-400 hover:underline">
                        Enabled (4s)
                    </button>
                </div>

                <!-- Last Updated Timer -->
                <div class="text-[11px] text-slate-400 hidden md:block">
                    Last polled: <span id="lastUpdated" class="text-slate-200 font-mono">Just now</span>
                </div>

                <!-- Admin Profile Pill -->
                <div class="flex items-center gap-3 pl-2 border-l border-slate-800">
                    <div class="w-9 h-9 rounded-full bg-slate-800 flex items-center justify-center text-emerald-400 font-bold border border-slate-700">
                        <i class="fa-solid fa-user-shield"></i>
                    </div>
                    <div class="hidden lg:block text-left">
                        <p class="text-xs font-bold text-white"><?= htmlspecialchars($adminName) ?></p>
                        <p class="text-[10px] text-slate-400"><?= htmlspecialchars($adminEmail) ?></p>
                    </div>
                    <a href="logout.php" title="Sign Out" class="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg transition-colors ml-1">
                        <i class="fa-solid fa-arrow-right-from-bracket"></i>
                    </a>
                </div>
            </div>
        </div>
    </header>

    <!-- Main Content Container -->
    <main class="flex-1 max-w-7xl mx-auto w-full px-4 sm:px-6 lg:px-8 py-8 space-y-8">

        <!-- 1. Live KPI Counters -->
        <section class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
            <!-- Card 1: Live Online Users -->
            <div class="bg-slate-900/60 border border-slate-800/80 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                <div class="absolute -right-4 -bottom-4 w-24 h-24 bg-emerald-500/10 rounded-full blur-xl pointer-events-none"></div>
                <div class="flex items-center justify-between">
                    <div>
                        <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Online Right Now</p>
                        <h2 id="kpiOnlineUsers" class="text-3xl font-black text-white mt-1">--</h2>
                    </div>
                    <div class="w-12 h-12 rounded-xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400 text-xl">
                        <i class="fa-solid fa-signal pulse-live"></i>
                    </div>
                </div>
                <p id="kpiOnlinePercentage" class="text-[11px] text-emerald-400 mt-3 font-medium flex items-center gap-1.5">
                    <span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> Active on mobile or web
                </p>
            </div>

            <!-- Card 2: Active Ongoing Calls -->
            <div class="bg-slate-900/60 border border-slate-800/80 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                <div class="absolute -right-4 -bottom-4 w-24 h-24 bg-blue-500/10 rounded-full blur-xl pointer-events-none"></div>
                <div class="flex items-center justify-between">
                    <div>
                        <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Active Live Calls</p>
                        <h2 id="kpiActiveCalls" class="text-3xl font-black text-white mt-1">--</h2>
                    </div>
                    <div class="w-12 h-12 rounded-xl bg-blue-500/15 border border-blue-500/30 flex items-center justify-center text-blue-400 text-xl">
                        <i class="fa-solid fa-video"></i>
                    </div>
                </div>
                <p id="kpiActiveCallsNote" class="text-[11px] text-blue-400 mt-3 font-medium flex items-center gap-1.5">
                    <span class="w-1.5 h-1.5 rounded-full bg-blue-400"></span> WebRTC Live Channels
                </p>
            </div>

            <!-- Card 3: Total Users Registered -->
            <div class="bg-slate-900/60 border border-slate-800/80 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                <div class="absolute -right-4 -bottom-4 w-24 h-24 bg-indigo-500/10 rounded-full blur-xl pointer-events-none"></div>
                <div class="flex items-center justify-between">
                    <div>
                        <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Registered Users</p>
                        <h2 id="kpiTotalUsers" class="text-3xl font-black text-white mt-1">--</h2>
                    </div>
                    <div class="w-12 h-12 rounded-xl bg-indigo-500/15 border border-indigo-500/30 flex items-center justify-center text-indigo-400 text-xl">
                        <i class="fa-solid fa-users"></i>
                    </div>
                </div>
                <p id="kpiUserBreakdown" class="text-[11px] text-slate-400 mt-3 font-medium">
                    Loading accounts breakdown...
                </p>
            </div>

            <!-- Card 4: Platform Revenue -->
            <div class="bg-slate-900/60 border border-slate-800/80 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                <div class="absolute -right-4 -bottom-4 w-24 h-24 bg-amber-500/10 rounded-full blur-xl pointer-events-none"></div>
                <div class="flex items-center justify-between">
                    <div>
                        <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Platform Revenue</p>
                        <h2 id="kpiRevenue" class="text-3xl font-black text-white mt-1">--</h2>
                    </div>
                    <div class="w-12 h-12 rounded-xl bg-amber-500/15 border border-amber-500/30 flex items-center justify-center text-amber-400 text-xl">
                        <i class="fa-solid fa-indian-rupee-sign"></i>
                    </div>
                </div>
                <p id="kpiCallsMinutes" class="text-[11px] text-slate-400 mt-3 font-medium">
                    Loading call session totals...
                </p>
            </div>
        </section>

        <!-- 2. Real-Time Ongoing Calls Section -->
        <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
            <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                <div class="flex items-center gap-3">
                    <span class="w-3 h-3 rounded-full bg-blue-500 pulse-live"></span>
                    <h3 class="font-bold text-white text-base">Active Calls in Progress (WebRTC Real-Time)</h3>
                    <span id="activeCallBadge" class="px-2 py-0.5 rounded-full text-xs font-extrabold bg-blue-500/20 text-blue-400 border border-blue-500/30">0 Live</span>
                </div>
                <button onclick="pollLiveData()" class="text-xs text-slate-400 hover:text-white flex items-center gap-1.5 transition-colors">
                    <i class="fa-solid fa-arrows-rotate"></i> Poll Now
                </button>
            </div>

            <div id="activeCallsContainer" class="p-6">
                <!-- Dynamic injected via JS -->
                <div class="text-center py-8 text-slate-500 text-sm">
                    <i class="fa-solid fa-phone-slash text-2xl mb-2 text-slate-600"></i>
                    <p>No active calls right now. Monitoring incoming WebRTC signals in real-time...</p>
                </div>
            </div>
        </section>

        <!-- 3. Users Activity & Monitoring Section -->
        <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
            <!-- Header & Filter Toolbar -->
            <div class="p-6 border-b border-slate-800 space-y-4">
                <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                    <div>
                        <h3 class="font-bold text-white text-lg flex items-center gap-2">
                            <i class="fa-solid fa-user-check text-emerald-400"></i> Live User Monitoring & Presence Control
                        </h3>
                        <p class="text-xs text-slate-400 mt-0.5">Real-time status, FCM push device connection, and manual status override</p>
                    </div>
                    <div class="text-xs font-mono text-slate-400 bg-slate-950 px-3 py-1.5 rounded-lg border border-slate-800">
                        Total Users: <span id="filteredCount" class="text-white font-bold">0</span>
                    </div>
                </div>

                <!-- Filters -->
                <div class="grid grid-cols-1 sm:grid-cols-3 gap-3">
                    <!-- Search Input -->
                    <div class="relative">
                        <span class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none text-slate-500 text-xs">
                            <i class="fa-solid fa-magnifying-glass"></i>
                        </span>
                        <input type="text" id="searchInput" oninput="renderUsersTable()" placeholder="Search by name, email, title..."
                               class="w-full pl-9 pr-3 py-2 bg-slate-950 border border-slate-800 rounded-xl text-xs text-white placeholder-slate-500 focus:outline-none focus:border-emerald-500 transition-colors">
                    </div>

                    <!-- Role Filter -->
                    <select id="roleFilter" onchange="renderUsersTable()"
                            class="bg-slate-950 border border-slate-800 rounded-xl px-3 py-2 text-xs text-white focus:outline-none focus:border-emerald-500">
                        <option value="all">All Roles (Consultants & Clients)</option>
                        <option value="consultant">Consultants Only</option>
                        <option value="client">Clients Only</option>
                        <option value="admin">Administrators</option>
                    </select>

                    <!-- Status Filter -->
                    <select id="statusFilter" onchange="renderUsersTable()"
                            class="bg-slate-950 border border-slate-800 rounded-xl px-3 py-2 text-xs text-white focus:outline-none focus:border-emerald-500">
                        <option value="all">All Statuses</option>
                        <option value="online">🟢 Online Only</option>
                        <option value="offline">⚪ Offline Only</option>
                    </select>
                </div>
            </div>

            <!-- Table of Users -->
            <div class="overflow-x-auto">
                <table class="w-full text-left text-xs">
                    <thead class="bg-slate-950 text-slate-400 font-bold uppercase tracking-wider text-[11px] border-b border-slate-800">
                        <tr>
                            <th class="py-3.5 px-6">User</th>
                            <th class="py-3.5 px-4">Role & Specialization</th>
                            <th class="py-3.5 px-4">Live Status</th>
                            <th class="py-3.5 px-4">Hourly Rate</th>
                            <th class="py-3.5 px-4">FCM Push Device</th>
                            <th class="py-3.5 px-4">Last Activity</th>
                            <th class="py-3.5 px-6 text-right">Admin Controls</th>
                        </tr>
                    </thead>
                    <tbody id="usersTableBody" class="divide-y divide-slate-800/60">
                        <!-- Rendered dynamically -->
                    </tbody>
                </table>
            </div>
        </section>

        <!-- 4. Historical Call Logs Section -->
        <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
            <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                <h3 class="font-bold text-white text-base flex items-center gap-2">
                    <i class="fa-solid fa-clock-rotate-left text-indigo-400"></i> Recent Consultation Logs
                </h3>
                <span class="text-xs text-slate-400">Last 15 Sessions</span>
            </div>

            <div class="overflow-x-auto">
                <table class="w-full text-left text-xs">
                    <thead class="bg-slate-950 text-slate-400 font-bold uppercase tracking-wider text-[11px] border-b border-slate-800">
                        <tr>
                            <th class="py-3 px-6">Room ID</th>
                            <th class="py-3 px-4">Caller (Client)</th>
                            <th class="py-3 px-4">Receiver (Consultant)</th>
                            <th class="py-3 px-4">Call Type</th>
                            <th class="py-3 px-4">Duration</th>
                            <th class="py-3 px-4">Cost (₹)</th>
                            <th class="py-3 px-4">Status</th>
                            <th class="py-3 px-6 text-right">Timestamp</th>
                        </tr>
                    </thead>
                    <tbody id="recentCallsBody" class="divide-y divide-slate-800/60">
                        <!-- Injected dynamically -->
                    </tbody>
                </table>
            </div>
        </section>

    </main>

    <!-- Notification Toast Container -->
    <div id="toastContainer" class="fixed bottom-5 right-5 z-50 space-y-2 pointer-events-none"></div>

    <!-- Client-side Monitoring Script -->
    <script>
        let isAutoRefresh = true;
        let pollTimer = null;
        let allUsersData = [];

        async function pollLiveData() {
            try {
                const response = await fetch('api.php?action=live_stats');
                if (!response.ok) return;
                const data = await response.json();

                if (data.success) {
                    updateKPIs(data.summary);
                    renderActiveCalls(data.active_calls);
                    allUsersData = data.users || [];
                    renderUsersTable();
                    renderRecentCalls(data.recent_calls);

                    const now = new Date();
                    document.getElementById('lastUpdated').textContent = now.toLocaleTimeString();
                }
            } catch (err) {
                console.error("Poll error:", err);
            }
        }

        function updateKPIs(summary) {
            document.getElementById('kpiOnlineUsers').textContent = summary.online_users;
            document.getElementById('kpiActiveCalls').textContent = summary.active_calls_count;
            document.getElementById('kpiTotalUsers').textContent = summary.total_users;
            document.getElementById('kpiRevenue').textContent = '₹' + summary.lifetime_revenue.toLocaleString('en-IN', {maximumFractionDigits: 0});

            const pct = summary.total_users > 0 ? Math.round((summary.online_users / summary.total_users) * 100) : 0;
            document.getElementById('kpiOnlinePercentage').innerHTML = `<span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> ${pct}% of total users online now`;

            document.getElementById('kpiUserBreakdown').textContent = `${summary.total_consultants} Consultants • ${summary.total_clients} Clients`;
            document.getElementById('kpiCallsMinutes').textContent = `${summary.lifetime_calls} calls • ${summary.lifetime_minutes} mins total`;

            document.getElementById('activeCallBadge').textContent = `${summary.active_calls_count} Live`;
        }

        function renderActiveCalls(calls) {
            const container = document.getElementById('activeCallsContainer');
            if (!calls || calls.length === 0) {
                container.innerHTML = `
                    <div class="text-center py-6 text-slate-500 text-xs">
                        <i class="fa-solid fa-headset text-2xl mb-2 text-slate-600"></i>
                        <p>No active calls right now. When users initiate calls on Android, they appear here live.</p>
                    </div>`;
                return;
            }

            let html = '<div class="grid grid-cols-1 md:grid-cols-2 gap-4">';
            calls.forEach(call => {
                const isRinging = call.status === 'ringing';
                const statusBadge = isRinging
                    ? `<span class="px-2.5 py-1 text-[10px] font-black tracking-widest uppercase bg-amber-500/20 text-amber-400 border border-amber-500/30 rounded-md pulse-live"><i class="fa-solid fa-phone-volume mr-1"></i> Ringing</span>`
                    : `<span class="px-2.5 py-1 text-[10px] font-black tracking-widest uppercase bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 rounded-md pulse-live"><i class="fa-solid fa-record-vinyl mr-1"></i> In Call</span>`;

                html += `
                    <div class="bg-slate-950/70 border border-slate-800 rounded-xl p-4 flex flex-col justify-between">
                        <div>
                            <div class="flex items-center justify-between mb-3">
                                <span class="font-mono text-[11px] text-slate-400">${call.room_id}</span>
                                ${statusBadge}
                            </div>
                            <div class="flex items-center justify-between py-2">
                                <div class="flex items-center gap-3">
                                    <img src="${call.caller_avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=100'}" class="w-9 h-9 rounded-full object-cover border border-slate-700">
                                    <div>
                                        <p class="font-bold text-white text-xs">${call.caller_name || 'Client'}</p>
                                        <p class="text-[10px] text-slate-400">Caller (${call.caller_role})</p>
                                    </div>
                                </div>
                                <div class="text-slate-600 px-2"><i class="fa-solid fa-arrow-right"></i></div>
                                <div class="flex items-center gap-3 text-right">
                                    <div>
                                        <p class="font-bold text-white text-xs">${call.receiver_name || 'Consultant'}</p>
                                        <p class="text-[10px] text-slate-400">Advisor (₹${call.receiver_rate || 0}/hr)</p>
                                    </div>
                                    <img src="${call.receiver_avatar || 'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?w=100'}" class="w-9 h-9 rounded-full object-cover border border-slate-700">
                                </div>
                            </div>
                        </div>
                        <div class="mt-3 pt-3 border-t border-slate-800/80 flex items-center justify-between">
                            <span class="text-[11px] text-slate-400"><i class="fa-solid fa-video text-blue-400 mr-1"></i> ${call.call_type.toUpperCase()} Call</span>
                            <button onclick="terminateCall('${call.room_id}')" class="px-3 py-1 bg-red-500/20 hover:bg-red-500/30 text-red-400 border border-red-500/30 rounded-lg text-xs font-bold transition-colors">
                                <i class="fa-solid fa-phone-slash mr-1"></i> Force Terminate
                            </button>
                        </div>
                    </div>`;
            });
            html += '</div>';
            container.innerHTML = html;
        }

        function renderUsersTable() {
            const query = (document.getElementById('searchInput').value || '').toLowerCase();
            const role = document.getElementById('roleFilter').value;
            const status = document.getElementById('statusFilter').value;

            const filtered = allUsersData.filter(u => {
                const matchQ = (u.name || '').toLowerCase().includes(query) ||
                               (u.email || '').toLowerCase().includes(query) ||
                               (u.title || '').toLowerCase().includes(query);
                const matchR = role === 'all' || u.role === role;
                const matchS = status === 'all' || (status === 'online' && u.is_online == 1) || (status === 'offline' && u.is_online == 0);
                return matchQ && matchR && matchS;
            });

            document.getElementById('filteredCount').textContent = filtered.length;
            const tbody = document.getElementById('usersTableBody');

            if (filtered.length === 0) {
                tbody.innerHTML = `<tr><td colspan="7" class="py-8 text-center text-slate-500">No users match filter criteria.</td></tr>`;
                return;
            }

            let html = '';
            filtered.forEach(u => {
                const isOnline = u.is_online == 1;
                const roleBadge = u.role === 'consultant'
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-emerald-500/15 text-emerald-400 border border-emerald-500/30">Advisor</span>`
                    : u.role === 'admin'
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-purple-500/15 text-purple-400 border border-purple-500/30">Admin</span>`
                    : `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-blue-500/15 text-blue-400 border border-blue-500/30">Client</span>`;

                const fcmBadge = u.device_token && u.device_token.length > 5
                    ? `<span class="text-emerald-400 font-bold inline-flex items-center gap-1"><i class="fa-solid fa-circle-check"></i> Connected</span>`
                    : `<span class="text-slate-500 font-medium inline-flex items-center gap-1"><i class="fa-solid fa-circle-xmark"></i> None</span>`;

                html += `
                    <tr class="hover:bg-slate-900/40 transition-colors">
                        <td class="py-3 px-6">
                            <div class="flex items-center gap-3">
                                <div class="relative">
                                    <img src="${u.avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=100'}" class="w-8 h-8 rounded-full object-cover border border-slate-700">
                                    <span class="absolute bottom-0 right-0 w-2.5 h-2.5 rounded-full ${isOnline ? 'bg-emerald-500 border border-slate-950' : 'bg-slate-600'}"></span>
                                </div>
                                <div>
                                    <p class="font-bold text-white text-xs">${u.name}</p>
                                    <p class="text-[10px] text-slate-400">${u.email}</p>
                                </div>
                            </div>
                        </td>
                        <td class="py-3 px-4">
                            ${roleBadge}
                            <p class="text-[10px] text-slate-400 mt-1 truncate max-w-[160px]">${u.title || (u.category ? '★ ' + u.category : 'Standard Account')}</p>
                        </td>
                        <td class="py-3 px-4">
                            <button onclick="toggleUserOnline(${u.id}, ${isOnline ? 0 : 1})" title="Click to override status"
                                    class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-bold border transition-all ${
                                        isOnline 
                                            ? 'bg-emerald-500/15 text-emerald-400 border-emerald-500/30 hover:bg-emerald-500/25' 
                                            : 'bg-slate-800 text-slate-400 border-slate-700 hover:bg-slate-700'
                                    }">
                                <span class="w-2 h-2 rounded-full ${isOnline ? 'bg-emerald-400 pulse-live' : 'bg-slate-500'}"></span>
                                ${isOnline ? 'Online' : 'Offline'}
                            </button>
                        </td>
                        <td class="py-3 px-4 font-mono font-bold text-slate-200">
                            ${u.role === 'consultant' ? '₹' + parseFloat(u.hourly_rate).toFixed(0) + '/hr' : '—'}
                        </td>
                        <td class="py-3 px-4">
                            ${fcmBadge}
                        </td>
                        <td class="py-3 px-4 text-slate-400 text-[11px]">
                            ${u.updated_at ? u.updated_at.substring(0, 16) : 'Recently'}
                        </td>
                        <td class="py-3 px-6 text-right">
                            <button onclick="deleteUser(${u.id}, '${u.name.replace("'", "\\'")}')" class="p-1.5 text-slate-500 hover:text-red-400 transition-colors" title="Delete Account">
                                <i class="fa-solid fa-trash-can"></i>
                            </button>
                        </td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        function renderRecentCalls(calls) {
            const tbody = document.getElementById('recentCallsBody');
            if (!calls || calls.length === 0) {
                tbody.innerHTML = `<tr><td colspan="8" class="py-6 text-center text-slate-500 text-xs">No historical call records found.</td></tr>`;
                return;
            }

            let html = '';
            calls.forEach(c => {
                let statusColor = 'bg-slate-800 text-slate-400 border-slate-700';
                if (c.status === 'ended') statusColor = 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30';
                if (c.status === 'rejected') statusColor = 'bg-red-500/10 text-red-400 border-red-500/30';
                if (c.status === 'ringing') statusColor = 'bg-amber-500/10 text-amber-400 border-amber-500/30';

                html += `
                    <tr class="hover:bg-slate-900/40">
                        <td class="py-2.5 px-6 font-mono text-slate-400 text-[11px]">${c.room_id}</td>
                        <td class="py-2.5 px-4 font-bold text-white">${c.caller_name || 'Client #' + c.caller_id}</td>
                        <td class="py-2.5 px-4 text-slate-300">${c.receiver_name || 'Advisor #' + c.receiver_id}</td>
                        <td class="py-2.5 px-4 uppercase text-[10px] font-bold text-slate-400">${c.call_type}</td>
                        <td class="py-2.5 px-4 text-slate-300">${c.duration_seconds > 0 ? Math.round(c.duration_seconds/60) + 'm ' + (c.duration_seconds%60) + 's' : '0s'}</td>
                        <td class="py-2.5 px-4 font-bold text-emerald-400">₹${parseFloat(c.total_cost || 0).toFixed(0)}</td>
                        <td class="py-2.5 px-4">
                            <span class="px-2 py-0.5 rounded text-[10px] font-bold border uppercase ${statusColor}">
                                ${c.status}
                            </span>
                        </td>
                        <td class="py-2.5 px-6 text-right text-slate-400 font-mono text-[11px]">${c.created_at || '—'}</td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        async function toggleUserOnline(userId, newStatus) {
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'toggle_online', user_id: userId, is_online: newStatus })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to update status", 'error');
            }
        }

        async function terminateCall(roomId) {
            if (!confirm(`Are you sure you want to terminate call session ${roomId}?`)) return;
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'terminate_call', room_id: roomId })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to terminate call", 'error');
            }
        }

        async function deleteUser(userId, userName) {
            if (!confirm(`Delete user "${userName}" (ID: ${userId})? This will remove all their call history.`)) return;
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'delete_user', user_id: userId })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to delete user", 'error');
            }
        }

        function toggleAutoRefresh() {
            isAutoRefresh = !isAutoRefresh;
            const btn = document.getElementById('toggleRefreshBtn');
            const dot = document.getElementById('livePulseDot');

            if (isAutoRefresh) {
                btn.textContent = 'Enabled (4s)';
                dot.className = 'w-2.5 h-2.5 rounded-full bg-emerald-500 pulse-live';
                pollTimer = setInterval(pollLiveData, 4000);
            } else {
                btn.textContent = 'Paused';
                dot.className = 'w-2.5 h-2.5 rounded-full bg-slate-500';
                clearInterval(pollTimer);
            }
        }

        function showToast(message, type = 'info') {
            const container = document.getElementById('toastContainer');
            const toast = document.createElement('div');
            const bg = type === 'success' ? 'bg-emerald-600 text-white border-emerald-400' : 'bg-red-600 text-white border-red-400';
            toast.className = `p-3 rounded-xl border shadow-xl text-xs font-bold transition-all transform duration-300 pointer-events-auto flex items-center gap-2 ${bg}`;
            toast.innerHTML = `<i class="fa-solid fa-circle-info"></i> <span>${message}</span>`;
            container.appendChild(toast);
            setTimeout(() => {
                toast.style.opacity = '0';
                setTimeout(() => toast.remove(), 300);
            }, 3000);
        }

        // Initialize polling on page load
        pollLiveData();
        pollTimer = setInterval(pollLiveData, 4000);
    </script>
</body>
</html>
