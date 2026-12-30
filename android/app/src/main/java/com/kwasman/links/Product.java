package com.kwasman.links;

import java.util.ArrayList;
import java.util.List;

/** A single market item, mirroring normalizeProduct() in src/lib/products.js. */
public final class Product {

    public String id = "";
    public String name = "Untitled item";
    public double price = 0;
    public String category = Config.DEFAULT_CATEGORY;
    public String description = "";
    public int stock = 0;
    public String image = "";
    public List<String> images = new ArrayList<>();
    public boolean featured = false;
    public boolean published = true;
    public long createdAt = 0;
    public long updatedAt = 0;

    /** Cover photo: the explicit image field, else the first uploaded photo. */
    public String cover() {
        if (image != null && !image.isEmpty()) return image;
        return images.isEmpty() ? "" : images.get(0);
    }

    /** Human-readable price, e.g. "KSh 12,500". */
    public String priceLabel() {
        return String.format(java.util.Locale.US, "KSh %,.0f", price);
    }
}
