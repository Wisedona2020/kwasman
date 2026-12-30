package com.kwasman.links;

import android.net.Uri;

import com.google.android.gms.tasks.Task;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.firestore.CollectionReference;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FieldValue;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.Query;
import com.google.firebase.firestore.QuerySnapshot;
import com.google.firebase.storage.FirebaseStorage;
import com.google.firebase.storage.StorageReference;
import com.google.firebase.storage.UploadTask;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Firestore CRUD + Storage uploads for products.
 *
 * <p>Mirrors src/lib/products.repo.js so the Android app and the web dashboard
 * read and write exactly the same documents.
 */
public final class ProductRepository {

    private final FirebaseFirestore db = FirebaseFirestore.getInstance();
    private final FirebaseStorage storage = FirebaseStorage.getInstance();

    private CollectionReference col() {
        return db.collection(Config.PRODUCTS);
    }

    /**
     * Public storefront query: everything, newest first.
     *
     * <p>This used to filter on `whereEqualTo("published", true)`. The Flutter
     * app never writes a `published` field, so every listing created from the
     * web dashboard was invisible here and the Android storefront was empty.
     * Listings are public by default (firestore.rules allows world reads), so
     * the filter is dropped rather than backfilled.
     */
    public Task<List<Product>> listPublished() {
        return col().get().continueWith(task -> {
            List<Product> out = new ArrayList<>();
            QuerySnapshot snap = task.getResult();
            if (snap != null) {
                for (DocumentSnapshot doc : snap.getDocuments()) {
                    out.add(fromDoc(doc));
                }
            }
            Collections.sort(out, (a, b) -> Long.compare(b.createdAt, a.createdAt));
            return out;
        });
    }

    /** Admin query: everything, newest first. */
    public Task<List<Product>> listAll() {
        return col().orderBy("createdAt", Query.Direction.DESCENDING).get().continueWith(task -> {
            List<Product> out = new ArrayList<>();
            QuerySnapshot snap = task.getResult();
            if (snap != null) {
                for (DocumentSnapshot doc : snap.getDocuments()) {
                    out.add(fromDoc(doc));
                }
            }
            return out;
        });
    }

    public Task<Product> get(String id) {
        return col().document(id).get().continueWith(task -> {
            DocumentSnapshot doc = task.getResult();
            return doc != null && doc.exists() ? fromDoc(doc) : null;
        });
    }

    public Task<String> create(Product product) {
        Map<String, Object> data = toPayload(product);
        data.put("createdAt", FieldValue.serverTimestamp());
        data.put("updatedAt", FieldValue.serverTimestamp());
        return col().add(data).continueWith(task -> task.getResult().getId());
    }

    public Task<Void> update(String id, Product product) {
        Map<String, Object> data = toPayload(product);
        data.put("updatedAt", FieldValue.serverTimestamp());
        return col().document(id).update(data);
    }

    public Task<Void> delete(String id) {
        return col().document(id).delete();
    }

    /**
     * Upload one image to Storage and resolve with its download URL.
     * Path: products/<productId|new>/<timestamp>-<safeName>
     */
    public Task<String> uploadImage(Uri file, String productId) {
        String safe = file.getLastPathSegment() == null
                ? "image"
                : file.getLastPathSegment().replaceAll("[^\\w.\\-]+", "_");
        String path = Config.STORAGE_PREFIX + "/" + (productId == null ? "new" : productId)
                + "/" + System.currentTimeMillis() + "-" + safe;
        StorageReference ref = storage.getReference().child(path);
        UploadTask upload = ref.putFile(file);
        return upload.continueWithTask(task -> {
            if (!task.isSuccessful()) throw task.getException();
            return ref.getDownloadUrl();
        }).continueWith(task -> task.getResult().toString());
    }

    /** Best-effort delete of a previously uploaded image; never fails the caller. */
    public void deleteImage(String url) {
        if (url == null || url.isEmpty()) return;
        try {
            storage.getReferenceFromUrl(url).delete();
        } catch (Exception ignored) {
            // Already gone, or not a Storage URL — nothing to do.
        }
    }

    // ---------------------------------------------------------------- mapping

    private static Product fromDoc(DocumentSnapshot doc) {
        Product p = new Product();
        p.id = doc.getId();
        String name = doc.getString("name");
        if (name != null && !name.isEmpty()) p.name = name;

        Double price = doc.getDouble("price");
        p.price = price == null ? 0 : price;

        String category = doc.getString("category");
        p.category = Config.CATEGORIES.contains(category) ? category : Config.DEFAULT_CATEGORY;

        String description = doc.getString("description");
        p.description = description == null ? "" : description;

        Long stock = doc.getLong("stock");
        p.stock = stock == null ? 0 : stock.intValue();

        String image = doc.getString("image");
        p.image = image == null ? "" : image;

        Object rawImages = doc.get("images");
        if (rawImages instanceof List) {
            for (Object o : (List<?>) rawImages) {
                if (o instanceof String && !((String) o).isEmpty()) p.images.add((String) o);
            }
        }
        if (p.images.isEmpty() && !p.image.isEmpty()) p.images.add(p.image);

        Boolean featured = doc.getBoolean("featured");
        p.featured = featured != null && featured;

        Boolean published = doc.getBoolean("published");
        p.published = published == null || published;

        Object created = doc.get("createdAt");
        p.createdAt = millis(created);
        Object updated = doc.get("updatedAt");
        p.updatedAt = millis(updated);
        return p;
    }

    private static long millis(Object value) {
        if (value instanceof com.google.firebase.Timestamp) {
            return ((com.google.firebase.Timestamp) value).toDate().getTime();
        }
        if (value instanceof Number) return ((Number) value).longValue();
        return 0;
    }

    private static Map<String, Object> toPayload(Product p) {
        Map<String, Object> data = new HashMap<>();
        data.put("name", p.name == null ? "" : p.name.trim());
        data.put("price", p.price);
        data.put("category", Config.CATEGORIES.contains(p.category) ? p.category : Config.DEFAULT_CATEGORY);
        data.put("description", p.description == null ? "" : p.description.trim());
        data.put("stock", p.stock);
        data.put("image", p.cover());
        data.put("images", new ArrayList<>(p.images));
        data.put("featured", p.featured);
        data.put("published", p.published);
        return data;
    }

    /** Validate the admin form. Returns a field -> message map (empty when valid). */
    public static Map<String, String> validate(Product p) {
        Map<String, String> errors = new HashMap<>();
        String name = p.name == null ? "" : p.name.trim();
        if (name.length() < 2) errors.put("name", "Name must be at least 2 characters.");
        if (!(p.price > 0)) errors.put("price", "Price must be greater than 0.");
        if (p.stock < 0) errors.put("stock", "Stock cannot be negative.");
        if (p.category != null && !Config.CATEGORIES.contains(p.category)) {
            errors.put("category", "Unknown category.");
        }
        if (p.description != null && p.description.length() > 2000) {
            errors.put("description", "Description must be 2000 characters or fewer.");
        }
        return errors;
    }

    /** Convenience: run a task and block, for use on background threads only. */
    public static <T> T await(Task<T> task) throws Exception {
        return Tasks.await(task);
    }
}
