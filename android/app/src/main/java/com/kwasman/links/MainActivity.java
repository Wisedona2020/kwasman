package com.kwasman.links;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.List;

/** Public storefront: browse, search, filter and enquire about products. */
public final class MainActivity extends Activity {

    private final List<Product> all = new ArrayList<>();
    private final List<Product> shown = new ArrayList<>();

    private LinearLayout listBox;
    private TextView status;
    private TextView countLabel;
    private EditText search;
    private Button categoryButton;
    private Button sortButton;

    private String activeCategory = "All";
    private boolean sortByPrice = false;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(buildUi());
        loadProducts();
    }

    // ------------------------------------------------------------------- UI

    private View buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.SURFACE);
        root.setPadding(Ui.dp(this, 16), Ui.dp(this, 20), Ui.dp(this, 16), 0);

        LinearLayout header = Ui.row(this);
        TextView title = Ui.title(this, Config.APP_NAME);
        header.addView(title, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        Button admin = new Button(this);
        admin.setText("Admin");
        admin.setContentDescription("Open the admin dashboard");
        admin.setOnClickListener(v -> startActivity(new Intent(this, AdminActivity.class)));
        header.addView(admin);
        root.addView(header);

        root.addView(Ui.muted(this, Config.BUSINESS_LOCATION + " · " + Config.BUSINESS_EMAIL));
        root.addView(Ui.spacer(this, 12));

        search = new EditText(this);
        search.setHint("Search products");
        search.setSingleLine(true);
        search.setContentDescription("Search products");
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int a, int b, int c) {}
            @Override public void onTextChanged(CharSequence s, int a, int b, int c) {}
            @Override public void afterTextChanged(Editable s) { applyFilters(); }
        });
        root.addView(search);

        LinearLayout controls = Ui.row(this);
        categoryButton = new Button(this);
        categoryButton.setAllCaps(false);
        categoryButton.setOnClickListener(v -> cycleCategory());
        controls.addView(categoryButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        sortButton = new Button(this);
        sortButton.setAllCaps(false);
        sortButton.setOnClickListener(v -> {
            sortByPrice = !sortByPrice;
            applyFilters();
        });
        controls.addView(sortButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        root.addView(controls);

        countLabel = Ui.muted(this, "");
        root.addView(countLabel);

        status = Ui.text(this, "Loading products…", 15, Ui.MUTED);
        status.setPadding(0, Ui.dp(this, 8), 0, Ui.dp(this, 8));
        root.addView(status);

        ScrollView scroll = new ScrollView(this);
        listBox = new LinearLayout(this);
        listBox.setOrientation(LinearLayout.VERTICAL);
        listBox.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 24));
        scroll.addView(listBox);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));

        updateControlLabels();
        return root;
    }

    private void updateControlLabels() {
        categoryButton.setText("Category: " + activeCategory);
        sortButton.setText(sortByPrice ? "Sort: Price ↑" : "Sort: Newest");
    }

    private void cycleCategory() {
        List<String> options = new ArrayList<>();
        options.add("All");
        options.addAll(Config.CATEGORIES);
        int next = (options.indexOf(activeCategory) + 1) % options.size();
        activeCategory = options.get(next);
        updateControlLabels();
        applyFilters();
    }

    // ---------------------------------------------------------------- data

    private void loadProducts() {
        status.setText("Loading products…");
        Ui.setVisible(status, true);
        new ProductRepository().listPublished()
                .addOnSuccessListener(products -> {
                    all.clear();
                    all.addAll(products);
                    applyFilters();
                })
                .addOnFailureListener(e -> {
                    status.setText("Could not load products: " + e.getMessage());
                    Ui.setVisible(status, true);
                });
    }

    private void applyFilters() {
        String q = search.getText().toString().trim().toLowerCase();
        shown.clear();
        for (Product p : all) {
            if (!"All".equals(activeCategory) && !activeCategory.equals(p.category)) continue;
            if (!q.isEmpty()) {
                String haystack = (p.name + " " + p.description + " " + p.category).toLowerCase();
                if (!haystack.contains(q)) continue;
            }
            shown.add(p);
        }
        if (sortByPrice) {
            shown.sort((a, b) -> Double.compare(a.price, b.price));
        } else {
            shown.sort((a, b) -> Long.compare(b.createdAt, a.createdAt));
        }
        render();
    }

    private void render() {
        listBox.removeAllViews();
        countLabel.setText(shown.size() + (shown.size() == 1 ? " item" : " items"));

        if (shown.isEmpty()) {
            status.setText(all.isEmpty()
                    ? "No products yet. Add some from the admin dashboard."
                    : "No products match your search.");
            Ui.setVisible(status, true);
            return;
        }
        Ui.setVisible(status, false);

        for (Product p : shown) {
            listBox.addView(productCard(p));
        }
    }

    private View productCard(Product p) {
        LinearLayout card = Ui.card(this);

        LinearLayout top = Ui.row(this);
        TextView name = Ui.heading(this, Ui.ellipsize(p.name, 60));
        top.addView(name, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        if (p.featured) {
            TextView badge = Ui.text(this, "FEATURED", 11, Ui.ACCENT);
            badge.setTypeface(Typeface.DEFAULT_BOLD);
            badge.setPadding(Ui.dp(this, 6), Ui.dp(this, 2), Ui.dp(this, 6), Ui.dp(this, 2));
            top.addView(badge);
        }
        card.addView(top);

        TextView price = Ui.text(this, p.priceLabel(), 17, Ui.ACCENT);
        price.setTypeface(Typeface.DEFAULT_BOLD);
        card.addView(price);

        card.addView(Ui.muted(this, p.category + " · " + (p.stock > 0 ? p.stock + " in stock" : "Out of stock")));

        if (!p.description.isEmpty()) {
            TextView desc = Ui.text(this, Ui.ellipsize(p.description, 160), 14, Color.DKGRAY);
            desc.setPadding(0, Ui.dp(this, 6), 0, 0);
            card.addView(desc);
        }

        LinearLayout actions = Ui.row(this);
        actions.setPadding(0, Ui.dp(this, 10), 0, 0);

        Button enquire = new Button(this);
        enquire.setText("Enquire on WhatsApp");
        enquire.setAllCaps(false);
        enquire.setOnClickListener(v -> openWhatsApp(p));
        actions.addView(enquire, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        if (!p.cover().isEmpty()) {
            Button view = new Button(this);
            view.setText("Photo");
            view.setAllCaps(false);
            view.setOnClickListener(v -> openUrl(p.cover()));
            actions.addView(view);
        }
        card.addView(actions);
        return card;
    }

    private void openWhatsApp(Product p) {
        String message = "Hello " + Config.APP_NAME + ", I'm interested in: "
                + p.name + " (" + p.priceLabel() + ").";
        String url = "https://wa.me/" + Config.WHATSAPP_NUMBER
                + "?text=" + Uri.encode(message);
        openUrl(url);
    }

    private void openUrl(String url) {
        try {
            startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
        } catch (Exception ignored) {
            // No browser / WhatsApp installed — nothing sensible to do.
        }
    }
}
