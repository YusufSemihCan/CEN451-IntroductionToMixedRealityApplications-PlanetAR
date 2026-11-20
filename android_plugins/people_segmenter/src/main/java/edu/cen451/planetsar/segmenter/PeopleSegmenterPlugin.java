package edu.cen451.planetsar.segmenter;

import android.app.Activity;
import android.content.Context;
import android.graphics.Bitmap;
import android.os.SystemClock;

import androidx.annotation.NonNull;

import com.google.mediapipe.framework.image.BitmapImageBuilder;
import com.google.mediapipe.framework.image.ByteBufferExtractor;
import com.google.mediapipe.framework.image.MPImage;
import com.google.mediapipe.tasks.core.BaseOptions;
import com.google.mediapipe.tasks.core.Delegate;
import com.google.mediapipe.tasks.vision.core.RunningMode;
import com.google.mediapipe.tasks.vision.imagesegmenter.ImageSegmenter;
import com.google.mediapipe.tasks.vision.imagesegmenter.ImageSegmenterResult;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;
import java.util.List;
import java.util.Optional;

/**
 * People segmentation for Planets AR (Godot singleton "PlanetsARSegmenter").
 *
 * GDScript (PeopleSegmenter) hands over a small RGBA copy of the camera image as shown on screen;
 * MediaPipe's ImageSegmenter (selfie_segmenter.tflite) runs on it on its own thread, and the person
 * confidence mask (one byte per pixel, 255 = person) is picked up with take_mask() a frame or two
 * later. Only one image is in flight at a time; submit() refuses while the previous one runs.
 */
public class PeopleSegmenterPlugin extends GodotPlugin {
	private static final String MODEL_ASSET = "selfie_segmenter.tflite";

	private final Object lock = new Object();
	private ImageSegmenter segmenter;
	private volatile boolean busy = false;
	private Bitmap bitmap;            // reused; only touched again after the previous result arrived
	private long lastTimestampMs = 0;
	// Guarded by lock.
	private byte[] mask = new byte[0];
	private int maskWidth = 0;
	private int maskHeight = 0;
	private boolean fresh = false;
	private String error = "";

	public PeopleSegmenterPlugin(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "PlanetsARSegmenter";
	}

	/** Loads the model. Returns "" on success, otherwise why it failed. */
	@UsedByGodot
	public String start() {
		if (segmenter != null) {
			return "";
		}
		Activity activity = getActivity();
		if (activity == null) {
			return "no Android activity";
		}
		Context context = activity.getApplicationContext();
		try {
			// Read the model ourselves, so it works whether or not the APK compressed the asset.
			ByteBuffer model = readAsset(context, MODEL_ASSET);
			ImageSegmenter.ImageSegmenterOptions options = ImageSegmenter.ImageSegmenterOptions.builder()
					.setBaseOptions(BaseOptions.builder()
							.setModelAssetBuffer(model)
							.setDelegate(Delegate.CPU)   // small model: CPU is fast and never fights Godot for the GPU
							.build())
					.setRunningMode(RunningMode.LIVE_STREAM)
					.setOutputConfidenceMasks(true)
					.setOutputCategoryMask(false)
					.setResultListener(this::onResult)
					.setErrorListener(e -> {
						synchronized (lock) {
							error = "segmentation failed: " + e.getMessage();
						}
						busy = false;
					})
					.build();
			segmenter = ImageSegmenter.createFromOptions(context, options);
			return "";
		} catch (Throwable t) {
			segmenter = null;
			return "segmentation model failed to load: " + t.getMessage();
		}
	}

	/** Segments an RGBA8 image of width × height. Returns false if busy or not started. */
	@UsedByGodot
	public boolean submit(byte[] rgba, int width, int height) {
		if (segmenter == null || busy || width <= 0 || height <= 0 || rgba == null || rgba.length != width * height * 4) {
			return false;
		}
		if (bitmap == null || bitmap.getWidth() != width || bitmap.getHeight() != height) {
			bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888);
		}
		bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba));   // ARGB_8888 is stored as R, G, B, A bytes
		long now = SystemClock.uptimeMillis();
		if (now <= lastTimestampMs) {
			now = lastTimestampMs + 1;   // LIVE_STREAM needs strictly increasing timestamps
		}
		lastTimestampMs = now;
		busy = true;
		try {
			segmenter.segmentAsync(new BitmapImageBuilder(bitmap).build(), now);
			return true;
		} catch (Throwable t) {
			busy = false;
			synchronized (lock) {
				error = "segmentation failed: " + t.getMessage();
			}
			return false;
		}
	}

	/** The newest mask (width × height bytes, 255 = person) if it wasn't taken yet, else empty. */
	@UsedByGodot
	public byte[] take_mask() {
		synchronized (lock) {
			if (!fresh) {
				return new byte[0];
			}
			fresh = false;
			return mask;
		}
	}

	@UsedByGodot
	public int mask_width() {
		synchronized (lock) {
			return maskWidth;
		}
	}

	@UsedByGodot
	public int mask_height() {
		synchronized (lock) {
			return maskHeight;
		}
	}

	@UsedByGodot
	public String last_error() {
		synchronized (lock) {
			return error;
		}
	}

	@UsedByGodot
	public void stop() {
		if (segmenter != null) {
			segmenter.close();
			segmenter = null;
		}
		busy = false;
	}

	@Override
	public void onMainDestroy() {
		stop();
		super.onMainDestroy();
	}

	private void onResult(ImageSegmenterResult result, MPImage input) {
		try {
			Optional<List<MPImage>> masks = result.confidenceMasks();
			if (!masks.isPresent() || masks.get().isEmpty()) {
				return;
			}
			// selfie_segmenter has a single output: the person confidence.
			MPImage person = masks.get().get(0);
			int w = person.getWidth();
			int h = person.getHeight();
			FloatBuffer values = ByteBufferExtractor.extract(person).order(ByteOrder.nativeOrder()).asFloatBuffer();
			if (values.remaining() < w * h) {
				return;
			}
			byte[] out = new byte[w * h];
			for (int i = 0; i < out.length; i++) {
				float v = Math.max(0f, Math.min(1f, values.get(i)));
				out[i] = (byte) Math.round(v * 255f);
			}
			synchronized (lock) {
				mask = out;
				maskWidth = w;
				maskHeight = h;
				fresh = true;
				error = "";
			}
		} catch (Throwable t) {
			synchronized (lock) {
				error = "segmentation result: " + t.getMessage();
			}
		} finally {
			busy = false;
		}
	}

	private static ByteBuffer readAsset(Context context, String name) throws Exception {
		try (InputStream in = context.getAssets().open(name)) {
			ByteArrayOutputStream bytes = new ByteArrayOutputStream();
			byte[] chunk = new byte[64 * 1024];
			int n;
			while ((n = in.read(chunk)) > 0) {
				bytes.write(chunk, 0, n);
			}
			byte[] data = bytes.toByteArray();
			ByteBuffer buffer = ByteBuffer.allocateDirect(data.length).order(ByteOrder.nativeOrder());
			buffer.put(data);
			buffer.rewind();
			return buffer;
		}
	}
}
