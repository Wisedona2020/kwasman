package com.kwasman.links;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Shared constants for the Kwasman Links Ventures Android app.
 *
 * <p>These MUST mirror src/lib/config.js, firestore.rules and storage.rules in
 * the web project — the client-side admin check is UX only, the real security
 * boundary is the Firestore/Storage rules.
 */
public final class Config {

    private Config() {}

    public static final String APP_NAME = "Kwasman Links Ventures";

    /**
     * Firestore collection holding product documents.
     *
     * <p>MUST match the Flutter app, which reads and writes `cars`
     * (see lib/services/car_repository.dart) and the rules in firestore.rules.
     * This was `products`, which pointed the Android app at an empty
     * collection — the storefront showed nothing and admin writes went
     * somewhere the web app never reads.
     */
    public static final String PRODUCTS = "cars";

    /** Shop sections, in the order they appear in the category picker. */
    public static final List<String> CATEGORIES = Collections.unmodifiableList(Arrays.asList(
            "Cars / Spare Parts",
            "Perfumes",
            "Clothes",
            "Phones & Electronics"
    ));

    public static final String DEFAULT_CATEGORY = CATEGORIES.get(0);

    /** Admin allowlist. Mirrors isAdmin() in firestore.rules / storage.rules. */
    public static final List<String> ADMIN_EMAILS = Collections.unmodifiableList(Arrays.asList(
            "kwasmanapparel@gmail.com",
            "wisedona2020@gmail.com"
    ));

    /**
     * Business contact details shown on the storefront.
     *
     * <p>These are only the FALLBACK values. The live values are admin-editable
     * and stored in Firestore under settings/contact — see
     * lib/services/settings_repository.dart. The WhatsApp number here was a
     * placeholder ("254700000000") that would have sent every enquiry into
     * the void, so it now matches the shop's real number.
     */
    public static final String WHATSAPP_NUMBER = "233000000000";
    public static final String BUSINESS_EMAIL = "kwasmanapparel@gmail.com";
    public static final String BUSINESS_LOCATION = "Accra, Ghana";

    /**
     * Storage path prefix for product photos: cars/<carId>/<file>.
     *
     * <p>MUST match PhotoStorage in lib/services/photo_storage.dart and the
     * `match /cars/{carId}/{fileName}` rule in storage.rules. This was
     * `products`, so Android uploads landed outside the rule that grants
     * admin writes and every upload failed with permission-denied.
     */
    public static final String STORAGE_PREFIX = "cars";

    public static boolean isAdminEmail(String email) {
        return email != null && ADMIN_EMAILS.contains(email.trim().toLowerCase());
    }
}
