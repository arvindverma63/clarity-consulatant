<?php
/**
 * Admin: Consultation Pricing & Wallet Recharge Packages.
 * Allows managing call rates, minute recharge packages, and bonus minutes.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/wallet_helper.php';
require_once __DIR__ . '/../helpers/settings.php';

$db = new Database();
try {
    WalletHelper::ensureSchema($conn, $db->getDriver());
} catch (Exception $e) {}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $action = $_POST['action'] ?? '';

    try {
        if ($action === 'save_general') {
            $freeMinutes = max(0, intval($_POST['free_minutes_new_user'] ?? 1));
            $defaultRate = max(0, floatval($_POST['default_call_rate_per_min'] ?? 10.00));
            $sharePercent = max(0, min(100, intval($_POST['consultant_share_percent'] ?? 70)));

            AppSettings::set($conn, 'free_minutes_new_user', (string)$freeMinutes);
            AppSettings::set($conn, 'default_call_rate_per_min', (string)$defaultRate);
            AppSettings::set($conn, 'consultant_share_percent', (string)$sharePercent);

            flash('General consultation pricing settings saved successfully.');
        } elseif ($action === 'save_package') {
            $origId = trim($_POST['original_id'] ?? '');
            $rawId = strtolower(trim($_POST['id'] ?? ''));
            $title = trim($_POST['title'] ?? '');
            $minutes = intval($_POST['minutes'] ?? 0);
            $price = floatval($_POST['price_inr'] ?? 0);
            $discount = trim($_POST['discount'] ?? '');
            $isPopular = !empty($_POST['is_popular']);

            if ($minutes <= 0) {
                throw new InvalidArgumentException('Minutes must be greater than 0.');
            }
            if ($price <= 0) {
                throw new InvalidArgumentException('Price must be greater than ₹0.');
            }

            // Generate clean ID slug if not provided
            $id = preg_replace('/[^a-z0-9_-]/', '', $rawId);
            if ($id === '') {
                $id = 'pack_' . $minutes;
            }

            if ($title === '') {
                $title = $minutes . ' Minutes Pack';
            }

            $packages = WalletHelper::packages();
            $newPkg = [
                'id'         => $id,
                'minutes'    => $minutes,
                'price_inr'  => $price,
                'title'      => $title,
                'discount'   => $discount !== '' ? $discount : null,
                'is_popular' => $isPopular,
            ];

            $updated = false;
            foreach ($packages as $idx => $p) {
                if (($origId !== '' && $p['id'] === $origId) || ($origId === '' && $p['id'] === $id)) {
                    $packages[$idx] = $newPkg;
                    $updated = true;
                    break;
                }
            }
            if (!$updated) {
                // If ID already taken by another package when adding
                foreach ($packages as $p) {
                    if ($p['id'] === $id) {
                        throw new InvalidArgumentException("A package with ID '{$id}' already exists. Use a unique ID or minutes.");
                    }
                }
                $packages[] = $newPkg;
            }

            // Sort packages by minutes ascending
            usort($packages, fn($a, $b) => $a['minutes'] <=> $b['minutes']);

            WalletHelper::savePackages($conn, $packages);
            flash($updated ? "Package '{$title}' updated successfully." : "New package '{$title}' added successfully.");
        } elseif ($action === 'delete_package') {
            $id = trim($_POST['id'] ?? '');
            $packages = WalletHelper::packages();

            if (count($packages) <= 1) {
                throw new InvalidArgumentException('You must keep at least one active recharge package.');
            }

            $filtered = array_values(array_filter($packages, fn($p) => $p['id'] !== $id));
            if (count($filtered) === count($packages)) {
                throw new InvalidArgumentException('Package not found.');
            }

            WalletHelper::savePackages($conn, $filtered);
            flash('Recharge package deleted successfully.');
        } elseif ($action === 'reset_packages') {
            WalletHelper::savePackages($conn, WalletHelper::defaultPackages());
            flash('Recharge packages have been reset to factory defaults.');
        }
    } catch (InvalidArgumentException $e) {
        flash($e->getMessage(), 'error');
    } catch (PDOException $e) {
        flash('Database error: ' . $e->getMessage(), 'error');
    }

    redirect_back('pricing.php');
}

$packages = WalletHelper::packages();
$freeMinutes = intval(AppSettings::get('free_minutes_new_user', '1'));
$defaultRate = floatval(AppSettings::get('default_call_rate_per_min', '10.00'));
$consultantShare = intval(AppSettings::get('consultant_share_percent', '70'));

// Edit target if requested
$editId = trim($_GET['edit'] ?? '');
$editPkg = null;
if ($editId !== '') {
    foreach ($packages as $p) {
        if ($p['id'] === $editId) {
            $editPkg = $p;
            break;
        }
    }
}

// Stats
$minPrice = $packages ? min(array_column($packages, 'price_inr')) : 0;
$maxPrice = $packages ? max(array_column($packages, 'price_inr')) : 0;
$totalMinutesInPacks = $packages ? array_sum(array_column($packages, 'minutes')) : 0;

$inputCls = 'mt-1 w-full px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500';

admin_header('Pricing & Packages', 'pricing', 'Manage consultation minute recharge packages, default rates, and bonus credits');
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Active Packages', count($packages) . ' packages', 'Shown to clients in wallet') ?>
    <?= stat_card('Entry Price', money($minPrice), 'Lowest package price') ?>
    <?= stat_card('Top Pack Price', money($maxPrice), 'Highest package price') ?>
    <?= stat_card('New User Bonus', $freeMinutes . ' free minute' . ($freeMinutes === 1 ? '' : 's'), 'Granted upon first sign-up') ?>
</div>

<div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
    <!-- Left 2 Cols: Packages Table & Manager -->
    <div class="lg:col-span-2 space-y-6">
        <?php card_open('Client Recharge Minute Packages', '<span class="text-xs text-slate-500">' . count($packages) . ' configured</span>', false); ?>
        <div class="overflow-x-auto">
            <table class="w-full text-sm">
                <thead class="bg-slate-50 border-b border-slate-200 text-slate-600 text-xs uppercase tracking-wider">
                    <tr>
                        <th class="text-left font-medium px-5 py-3">Package</th>
                        <th class="text-left font-medium px-5 py-3">Minutes</th>
                        <th class="text-left font-medium px-5 py-3">Price</th>
                        <th class="text-left font-medium px-5 py-3">Rate / Min</th>
                        <th class="text-left font-medium px-5 py-3">Badge / Promo</th>
                        <th class="text-right font-medium px-5 py-3">Actions</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                <?php foreach ($packages as $pkg):
                    $perMin = $pkg['minutes'] > 0 ? round($pkg['price_inr'] / $pkg['minutes'], 2) : 0;
                    $isBeingEdited = ($editPkg && $editPkg['id'] === $pkg['id']);
                ?>
                    <tr class="table-row <?= $isBeingEdited ? 'bg-brand-50/60' : '' ?>">
                        <td class="px-5 py-3.5">
                            <div class="font-semibold text-slate-900 flex items-center gap-2">
                                <?= e($pkg['title']) ?>
                                <?php if (!empty($pkg['is_popular'])): ?>
                                    <span class="inline-flex items-center px-1.5 py-0.5 rounded text-[10px] font-bold bg-teal-100 text-teal-800 uppercase">Popular</span>
                                <?php endif; ?>
                            </div>
                            <div class="text-xs text-slate-400 font-mono">ID: <?= e($pkg['id']) ?></div>
                        </td>
                        <td class="px-5 py-3.5 font-medium text-slate-800">
                            <?= intval($pkg['minutes']) ?> mins
                        </td>
                        <td class="px-5 py-3.5 font-bold text-slate-900">
                            <?= money($pkg['price_inr']) ?>
                        </td>
                        <td class="px-5 py-3.5 text-slate-600">
                            ₹<?= number_format($perMin, 2) ?>/min
                        </td>
                        <td class="px-5 py-3.5 text-xs text-slate-500">
                            <?php if (!empty($pkg['discount'])): ?>
                                <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700 border border-emerald-200">
                                    <?= e($pkg['discount']) ?>
                                </span>
                            <?php else: ?>
                                <span class="text-slate-300">—</span>
                            <?php endif; ?>
                        </td>
                        <td class="px-5 py-3.5 text-right space-x-2 whitespace-nowrap">
                            <a href="pricing.php?edit=<?= urlencode($pkg['id']) ?>#package-form" class="inline-flex items-center px-2.5 py-1.5 rounded-lg text-xs font-medium bg-slate-100 text-slate-700 hover:bg-slate-200 transition-colors">
                                Edit
                            </a>
                            <form method="post" class="inline" onsubmit="return confirm('Are you sure you want to delete \'<?= e(addslashes($pkg['title'])) ?>\'?');">
                                <?= csrf_field() ?>
                                <input type="hidden" name="action" value="delete_package">
                                <input type="hidden" name="id" value="<?= e($pkg['id']) ?>">
                                <button type="submit" class="inline-flex items-center px-2.5 py-1.5 rounded-lg text-xs font-medium text-red-600 hover:bg-red-50 transition-colors">
                                    Delete
                                </button>
                            </form>
                        </td>
                    </tr>
                <?php endforeach; ?>
                </tbody>
            </table>
        </div>
        <div class="px-5 py-3 border-t border-slate-100 flex items-center justify-between">
            <span class="text-xs text-slate-500">Prices are securely enforced by the server on payment creation.</span>
            <form method="post" onsubmit="return confirm('Reset all recharge packages to the default Starter, Standard, Professional, and Executive packs?');">
                <?= csrf_field() ?>
                <input type="hidden" name="action" value="reset_packages">
                <button type="submit" class="text-xs font-medium text-slate-500 hover:text-slate-800 underline">
                    Reset to factory defaults
                </button>
            </form>
        </div>
        <?php card_close(); ?>

        <!-- Package Editor Form -->
        <div id="package-form">
            <?php card_open($editPkg ? 'Edit Recharge Package: ' . $editPkg['title'] : 'Add New Minute Package'); ?>
            <form method="post" class="space-y-4">
                <?= csrf_field() ?>
                <input type="hidden" name="action" value="save_package">
                <?php if ($editPkg): ?>
                    <input type="hidden" name="original_id" value="<?= e($editPkg['id']) ?>">
                <?php endif; ?>

                <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                    <div>
                        <label class="block text-sm font-medium text-slate-700">Package Title <span class="text-red-500">*</span></label>
                        <input name="title" required value="<?= e($editPkg['title'] ?? '') ?>" placeholder="e.g. Standard Pack" class="<?= $inputCls ?>">
                        <span class="text-xs text-slate-400">Display name seen by users in the app.</span>
                    </div>

                    <div>
                        <label class="block text-sm font-medium text-slate-700">Unique Package ID / Slug</label>
                        <input name="id" value="<?= e($editPkg['id'] ?? '') ?>" placeholder="e.g. pack_30 (leave blank to auto-generate)" class="<?= $inputCls ?> font-mono text-xs">
                        <span class="text-xs text-slate-400">Alphanumeric identifier (a-z, 0-9, _).</span>
                    </div>

                    <div>
                        <label class="block text-sm font-medium text-slate-700">Consultation Minutes <span class="text-red-500">*</span></label>
                        <input name="minutes" type="number" min="1" step="1" required value="<?= e($editPkg['minutes'] ?? '30') ?>" placeholder="e.g. 30" class="<?= $inputCls ?>">
                        <span class="text-xs text-slate-400">Minutes added to caller's balance on payment.</span>
                    </div>

                    <div>
                        <label class="block text-sm font-medium text-slate-700">Price in INR (₹) <span class="text-red-500">*</span></label>
                        <input name="price_inr" type="number" min="1" step="0.01" required value="<?= e($editPkg['price_inr'] ?? '349') ?>" placeholder="e.g. 349" class="<?= $inputCls ?>">
                        <span class="text-xs text-slate-400">Total amount charged via Razorpay in ₹.</span>
                    </div>
                </div>

                <div>
                    <label class="block text-sm font-medium text-slate-700">Discount Badge / Promo Subtitle</label>
                    <input name="discount" value="<?= e($editPkg['discount'] ?? '') ?>" placeholder="e.g. Save 15% or Best for single consultation" class="<?= $inputCls ?>">
                    <span class="text-xs text-slate-400">Shown in green below the minutes in the package card.</span>
                </div>

                <div class="flex items-center gap-2 pt-1">
                    <input type="checkbox" id="is_popular" name="is_popular" value="1" <?= !empty($editPkg['is_popular']) ? 'checked' : '' ?> class="rounded text-brand-600 focus:ring-brand-500 h-4 w-4">
                    <label for="is_popular" class="text-sm font-medium text-slate-700">
                        Mark as "Popular" (highlights card with teal border and Popular badge)
                    </label>
                </div>

                <div class="flex items-center gap-3 pt-3 border-t border-slate-100">
                    <button type="submit" class="px-5 py-2.5 rounded-lg bg-brand-600 text-white text-sm font-semibold hover:bg-brand-700 transition-colors">
                        <?= $editPkg ? 'Update Package' : 'Add Package' ?>
                    </button>
                    <?php if ($editPkg): ?>
                        <a href="pricing.php" class="px-4 py-2 rounded-lg text-sm font-medium text-slate-600 hover:bg-slate-100">
                            Cancel
                        </a>
                    <?php endif; ?>
                </div>
            </form>
            <?php card_close(); ?>
        </div>
    </div>

    <!-- Right 1 Col: General Pricing & Bonus Rules + Mobile App Preview -->
    <div class="space-y-6">
        <!-- General Rules -->
        <?php card_open('General Pricing & Bonus Rules'); ?>
        <form method="post" class="space-y-4">
            <?= csrf_field() ?>
            <input type="hidden" name="action" value="save_general">

            <div>
                <label class="block text-sm font-medium text-slate-700">New User Free Minutes</label>
                <input name="free_minutes_new_user" type="number" min="0" step="1" required value="<?= e($freeMinutes) ?>" class="<?= $inputCls ?>">
                <p class="mt-1 text-xs text-slate-500">Granted to first-time registered clients as a welcome gift (set to 0 to disable).</p>
            </div>

            <div>
                <label class="block text-sm font-medium text-slate-700">Guest User Free Minutes</label>
                <input type="text" disabled value="0 minutes (Disabled)" class="<?= $inputCls ?> bg-slate-100 text-slate-500 cursor-not-allowed">
                <p class="mt-1 text-xs text-slate-500">Guests receive 0 free minutes to prevent abuse. They must sign in or recharge to place calls.</p>
            </div>

            <div>
                <label class="block text-sm font-medium text-slate-700">Default Call Rate (₹ / min)</label>
                <input name="default_call_rate_per_min" type="number" min="0" step="0.5" required value="<?= e($defaultRate) ?>" class="<?= $inputCls ?>">
                <p class="mt-1 text-xs text-slate-500">Standard system rate per consultation minute.</p>
            </div>

            <div>
                <label class="block text-sm font-medium text-slate-700">Consultant Revenue Share (%)</label>
                <div class="relative">
                    <input name="consultant_share_percent" type="number" min="0" max="100" step="1" required value="<?= e($consultantShare) ?>" class="<?= $inputCls ?>">
                    <span class="absolute right-3 top-2.5 text-sm text-slate-400">%</span>
                </div>
                <p class="mt-1 text-xs text-slate-500">Percentage of call fees credited toward consultant payouts.</p>
            </div>

            <div class="pt-2">
                <button type="submit" class="w-full px-4 py-2.5 rounded-lg bg-brand-600 text-white text-sm font-semibold hover:bg-brand-700 transition-colors">
                    Save General Settings
                </button>
            </div>
        </form>
        <?php card_close(); ?>

        <!-- Live App Preview Mockup -->
        <?php card_open('Mobile App Live Preview', badge('In-App UI', 'teal')); ?>
        <p class="text-xs text-slate-500 mb-3">This is how your configured packages appear inside the client app's Wallet screen:</p>

        <div class="space-y-3 bg-slate-50 p-3 rounded-xl border border-slate-200">
            <?php foreach ($packages as $pkg):
                $isPop = !empty($pkg['is_popular']);
            ?>
                <div class="bg-white rounded-lg p-3 border <?= $isPop ? 'border-brand-600 ring-1 ring-brand-600' : 'border-slate-200' ?> shadow-sm">
                    <div class="flex items-start justify-between gap-2">
                        <div>
                            <div class="flex items-center gap-1.5">
                                <span class="font-semibold text-slate-800 text-sm"><?= e($pkg['title']) ?></span>
                                <?php if ($isPop): ?>
                                    <span class="px-1.5 py-0.5 rounded text-[9px] font-bold bg-teal-100 text-teal-800 uppercase">Popular</span>
                                <?php endif; ?>
                            </div>
                            <div class="text-xs text-slate-500 mt-0.5"><?= intval($pkg['minutes']) ?> minutes</div>
                            <?php if (!empty($pkg['discount'])): ?>
                                <div class="text-[11px] text-emerald-600 font-medium mt-0.5"><?= e($pkg['discount']) ?></div>
                            <?php endif; ?>
                        </div>
                        <div class="text-right">
                            <div class="font-bold text-slate-900 text-sm"><?= money($pkg['price_inr']) ?></div>
                            <span class="inline-block mt-1 px-3 py-1 rounded-md bg-brand-600 text-white text-[11px] font-medium">Buy</span>
                        </div>
                    </div>
                </div>
            <?php endforeach; ?>
        </div>
        <?php card_close(); ?>
    </div>
</div>

<?php
admin_footer();

