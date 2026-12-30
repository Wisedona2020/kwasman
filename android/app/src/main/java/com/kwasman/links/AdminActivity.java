package com.kwasman.links;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.TextView;

import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Admin dashboard: sign in with an allowlisted email, then create, edit and
 * delete products. Mirrors src/pages/admin.js in the web project.
 */
public final class AdminActivity extends Activity {

    private static final int PICK_IMAGE = 1001;

    private final ProductRepository repo = new ProductRepository();
    private final List<Product> products = new ArrayList<>();
    private final List<String> pendingImages = new ArrayList<>();

    private FirebaseAuth auth;
    private FirebaseUser user;

    private LinearLayout signInBox;
    private LinearLayout dashboard;
    private LinearLayout listBox;
    private TextView status;
    private TextView stats;

    private EditText nameField;
    private EditText priceField;
    private EditText stockField;
    private EditText descriptionField;
    private Spinner categorySpinner;
    private CheckBox featuredBox;
    private CheckBox publishedBox;
    private TextView imageLabel;
    private Button saveButton;

    private String editingId = null;

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        auth = FirebaseAuth.getInstance();
        setContentView(buildUi());
        auth.addAuthStateListener(firebaseAuth -> {
            user = firebaseAuth.getCurrentUser();
            renderAuthState();
        });
    }

    // ------------------------------------------------------------------- UI

    private View buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.SURFACE);
        root.setPadding(Ui.dp(this, 16), Ui.dp(this, 20), Ui.dp(this, 16), 0);

        LinearLayout header = Ui.row(this);
        header.addView(Ui.title(this, "Admin"), new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        Button back = new Button(this);
        back.setText("Shop");
        back.setAllCaps(false);
        back.setOnClickListener(v -> finish());
        header.addView(back);
        root.addView(header);
        root.addView(Ui.muted(this, Config.APP_NAME + " dashboard"));
        root.addView(Ui.spacer(this, 12));

        status = Ui.text(this, "", 15, Ui.MUTED);
        status.setPadding(0, Ui.dp(this, 6), 0, Ui.dp(this, 6));
        root.addView(status);

        ScrollView scroll = new ScrollView(this);
        LinearLayout body = new LinearLayout(this);
        body.setOrientation(LinearLayout.VERTICAL);
        body.setPadding(0, 0, 0, Ui.dp(this, 24));

        signInBox = buildSignInBox();
        body.addView(signInBox);

        dashboard = buildDashboard();
        body.addView(dashboard);

        scroll.addView(body);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    private LinearLayout buildSignInBox() {
        LinearLayout box = Ui.card(this);
        box.addView(Ui.heading(this, "Admin sign in"));
        box.addView(Ui.muted(this, "Sign in with an allowlisted Google account."));
        box.addView(Ui.spacer(this, 10));

        EditText email = new EditText(this);
        email.setHint("Admin email");
        email.setInputType(InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);
        email.setContentDescription("Admin email");
        box.addView(email);

        EditText password = new EditText(this);
        password.setHint("Password");
        password.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        password.setContentDescription("Password");
        box.addView(password);

        Button signIn = new Button(this);
        signIn.setText("Sign in");
        signIn.setAllCaps(false);
        signIn.setOnClickListener(v -> {
            String e = email.getText().toString().trim();
            String p = password.getText().toString();
            if (e.isEmpty() || p.isEmpty()) {
                status.setText("Enter your email and password.");
                return;
            }
            status.setText("Signing in…");
            auth.signInWithEmailAndPassword(e, p)
                    .addOnSuccessListener(result -> status.setText(""))
                    .addOnFailureListener(err -> status.setText("Sign in failed: " + err.getMessage()));
        });
        box.addView(signIn);
        return box;
    }

    private LinearLayout buildDashboard() {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);

        stats = Ui.muted(this, "");
        box.addView(stats);
        box.addView(Ui.spacer(this, 8));

        // ---- form card
        LinearLayout form = Ui.card(this);
        form.addView(Ui.heading(this, "Product"));

        nameField = field(form, "Name", InputType.TYPE_CLASS_TEXT);
        priceField = field(form, "Price (KSh)", InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL);
        stockField = field(form, "Stock", InputType.TYPE_CLASS_NUMBER);

        form.addView(Ui.muted(this, "Category"));
        categorySpinner = new Spinner(this);
        ArrayAdapter<String> adapter = new ArrayAdapter<>(
                this, android.R.layout.simple_spinner_item, Config.CATEGORIES);
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        categorySpinner.setAdapter(adapter);
        form.addView(categorySpinner);

        descriptionField = field(form, "Description", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        descriptionField.setSingleLine(false);
        descriptionField.setMinLines(3);

        featuredBox = new CheckBox(this);
        featuredBox.setText("Featured");
        form.addView(featuredBox);

        publishedBox = new CheckBox(this);
        publishedBox.setText("Published (visible in the shop)");
        publishedBox.setChecked(true);
        form.addView(publishedBox);

        imageLabel = Ui.muted(this, "No photos selected.");
        form.addView(imageLabel);

        LinearLayout imageRow = Ui.row(this);
        Button pick = new Button(this);
        pick.setText("Add photo");
        pick.setAllCaps(false);
        pick.setOnClickListener(v -> pickImage());
        imageRow.addView(pick, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        Button clear = new Button(this);
        clear.setText("Clear");
        clear.setAllCaps(false);
        clear.setOnClickListener(v -> {
            pendingImages.clear();
            updateImageLabel();
        });
        imageRow.addView(clear, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        form.addView(imageRow);

        LinearLayout saveRow = Ui.row(this);
        saveButton = new Button(this);
        saveButton.setText("Save product");
        saveButton.setAllCaps(false);
        saveButton.setOnClickListener(v -> saveProduct());
        saveRow.addView(saveButton, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        Button reset = new Button(this);
        reset.setText("New");
        reset.setAllCaps(false);
        reset.setOnClickListener(v -> resetForm());
        saveRow.addView(reset, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        form.addView(saveRow);
        box.addView(form);

        // ---- product list
        box.addView(Ui.heading(this, "Products"));
        listBox = new LinearLayout(this);
        listBox.setOrientation(LinearLayout.VERTICAL);
        box.addView(listBox);

        Button signOut = new Button(this);
        signOut.setText("Sign out");
        signOut.setAllCaps(false);
        signOut.setOnClickListener(v -> auth.signOut());
        box.addView(signOut);
        return box;
    }

    private EditText field(LinearLayout parent, String hint, int inputType) {
        parent.addView(Ui.muted(this, hint));
        EditText field = new EditText(this);
        field.setHint(hint);
        field.setInputType(inputType);
        field.setContentDescription(hint);
        parent.addView(field);
        return field;
    }

    // ------------------------------------------------------------ auth state

    private void renderAuthState() {
        boolean signedIn = user != null;
        Ui.setVisible(signInBox, !signedIn);
        Ui.setVisible(dashboard, signedIn);
        if (!signedIn) {
            status.setText("");
            return;
        }
        if (!Config.isAdminEmail(user.getEmail())) {
            status.setText("Signed in as " + user.getEmail()
                    + ", which is not an admin account. Sign out and use an allowlisted email.");
            Ui.setVisible(dashboard, false);
            return;
        }
        status.setText("Signed in as " + user.getEmail());
        loadProducts();
    }

    // ---------------------------------------------------------------- data

    private void loadProducts() {
        repo.listAll()
                .addOnSuccessListener(list -> {
                    products.clear();
                    products.addAll(list);
                    renderList();
                })
                .addOnFailureListener(e -> status.setText("Could not load products: " + e.getMessage()));
    }

    private void renderList() {
        listBox.removeAllViews();
        int published = 0;
        for (Product p : products) if (p.published) published++;
        stats.setText(products.size() + " products · " + published + " published");

        if (products.isEmpty()) {
            listBox.addView(Ui.muted(this, "No products yet — add one above."));
            return;
        }
        for (Product p : products) {
            LinearLayout card = Ui.card(this);
            LinearLayout top = Ui.row(this);
            top.addView(Ui.heading(this, Ui.ellipsize(p.name, 40)),
                    new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
            TextView price = Ui.text(this, p.priceLabel(), 15, Ui.ACCENT);
            price.setTypeface(Typeface.DEFAULT_BOLD);
            top.addView(price);
            card.addView(top);

            card.addView(Ui.muted(this, p.category + " · stock " + p.stock
                    + (p.published ? " · published" : " · hidden")
                    + (p.featured ? " · featured" : "")));

            LinearLayout actions = Ui.row(this);
            actions.setPadding(0, Ui.dp(this, 8), 0, 0);

            Button edit = new Button(this);
            edit.setText("Edit");
            edit.setAllCaps(false);
            edit.setOnClickListener(v -> editProduct(p));
            actions.addView(edit, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

            Button del = new Button(this);
            del.setText("Delete");
            del.setAllCaps(false);
            del.setTextColor(Ui.DANGER);
            del.setOnClickListener(v -> deleteProduct(p));
            actions.addView(del, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
            card.addView(actions);

            listBox.addView(card);
        }
    }

    // ---------------------------------------------------------------- form

    private void editProduct(Product p) {
        editingId = p.id;
        nameField.setText(p.name);
        priceField.setText(String.valueOf(p.price));
        stockField.setText(String.valueOf(p.stock));
        descriptionField.setText(p.description);
        featuredBox.setChecked(p.featured);
        publishedBox.setChecked(p.published);
        int index = Config.CATEGORIES.indexOf(p.category);
        categorySpinner.setSelection(Math.max(index, 0));
        pendingImages.clear();
        pendingImages.addAll(p.images);
        updateImageLabel();
        saveButton.setText("Update product");
        status.setText("Editing " + p.name);
    }

    private void resetForm() {
        editingId = null;
        nameField.setText("");
        priceField.setText("");
        stockField.setText("");
        descriptionField.setText("");
        featuredBox.setChecked(false);
        publishedBox.setChecked(true);
        categorySpinner.setSelection(0);
        pendingImages.clear();
        updateImageLabel();
        saveButton.setText("Save product");
        status.setText("");
    }

    private void updateImageLabel() {
        imageLabel.setText(pendingImages.isEmpty()
                ? "No photos selected."
                : pendingImages.size() + (pendingImages.size() == 1 ? " photo ready." : " photos ready."));
    }

    private void pickImage() {
        Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
        intent.setType("image/*");
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        startActivityForResult(Intent.createChooser(intent, "Select product photo"), PICK_IMAGE);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != PICK_IMAGE || resultCode != RESULT_OK || data == null) return;
        Uri uri = data.getData();
        if (uri == null) return;
        status.setText("Uploading photo…");
        repo.uploadImage(uri, editingId == null ? "new" : editingId)
                .addOnSuccessListener(url -> {
                    pendingImages.add(url);
                    updateImageLabel();
                    status.setText("Photo uploaded.");
                })
                .addOnFailureListener(e -> status.setText("Upload failed: " + e.getMessage()));
    }

    private void saveProduct() {
        Product p = new Product();
        p.name = nameField.getText().toString().trim();
        p.description = descriptionField.getText().toString().trim();
        p.category = (String) categorySpinner.getSelectedItem();
        p.featured = featuredBox.isChecked();
        p.published = publishedBox.isChecked();
        p.images = new ArrayList<>(pendingImages);
        p.image = p.cover();

        try {
            p.price = Double.parseDouble(priceField.getText().toString().trim());
        } catch (NumberFormatException e) {
            p.price = 0;
        }
        try {
            p.stock = Integer.parseInt(stockField.getText().toString().trim());
        } catch (NumberFormatException e) {
            p.stock = 0;
        }

        Map<String, String> errors = ProductRepository.validate(p);
        if (!errors.isEmpty()) {
            status.setText(errors.values().iterator().next());
            return;
        }

        status.setText("Saving…");
        if (editingId == null) {
            repo.create(p)
                    .addOnSuccessListener(id -> {
                        status.setText("Product created.");
                        resetForm();
                        loadProducts();
                    })
                    .addOnFailureListener(e -> status.setText("Save failed: " + e.getMessage()));
        } else {
            repo.update(editingId, p)
                    .addOnSuccessListener(v -> {
                        status.setText("Product updated.");
                        resetForm();
                        loadProducts();
                    })
                    .addOnFailureListener(e -> status.setText("Update failed: " + e.getMessage()));
        }
    }

    private void deleteProduct(Product p) {
        status.setText("Deleting " + p.name + "…");
        repo.delete(p.id)
                .addOnSuccessListener(v -> {
                    for (String url : p.images) repo.deleteImage(url);
                    if (editingId != null && editingId.equals(p.id)) resetForm();
                    status.setText("Deleted " + p.name + ".");
                    loadProducts();
                })
                .addOnFailureListener(e -> status.setText("Delete failed: " + e.getMessage()));
    }
}
