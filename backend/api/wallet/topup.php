<?php
/**
 * Deprecated: this endpoint credited minutes without taking payment.
 * Minutes are now added only after a verified Razorpay payment:
 *   POST /api/wallet/create_order.php  ->  Razorpay Checkout  ->  POST /api/wallet/verify_payment.php
 */

require_once __DIR__ . '/../../helpers/response.php';

ResponseHelper::initCors();
ResponseHelper::error("This endpoint is no longer available. Please update the app to buy minutes.", 410);
