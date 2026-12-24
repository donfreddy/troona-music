package com.donfreddy.troona

import java.nio.ByteBuffer
import kotlin.math.PI
import kotlin.math.pow
import kotlin.math.tan

/** One decoder output buffer's samples, 16-bit or float, read as -1..1. */
internal class Pcm {
    var isFloat = false
    private var shorts = ShortArray(0)
    private var floats = FloatArray(0)

    /** Copies [size] bytes of [buffer] (positioned, native order); the samples read. */
    fun read(buffer: ByteBuffer, size: Int): Int {
        val samples = if (isFloat) size / 4 else size / 2
        // One bulk copy: a get() per sample is slow.
        if (isFloat) {
            if (floats.size < samples) floats = FloatArray(samples)
            buffer.asFloatBuffer().get(floats, 0, samples)
        } else {
            if (shorts.size < samples) shorts = ShortArray(samples)
            buffer.asShortBuffer().get(shorts, 0, samples)
        }
        return samples
    }

    fun sample(i: Int): Double = if (isFloat) floats[i].toDouble() else shorts[i] / 32768.0
}

/**
 * The K-weighted power of decoded audio per segment, as ITU-R BS.1770
 * measures loudness: each channel through the K filter (a high shelf, then
 * a high pass), its mean square over the segment, summed over the channels
 * with their weights. The gating and the loudness itself are Dart's
 * (`LoudnessMeter`), where they are tested.
 *
 * A mono file is counted as two channels: it plays on both speakers.
 * The LFE is left out and the surrounds beside the listener weigh 1.41
 * (BS.1770: 60 to 120 degrees): in Android's order, 5.1's two after the
 * LFE, 7.1's last two (its backs count once). Other layouts count each
 * channel once.
 */
internal class KWeightedPower(private val segmentUs: Long) {
    private var powers = DoubleArray(256)
    private var count = 0

    private var rate = 0
    private var channels = 0
    private var weights = DoubleArray(0)

    /** Per channel: stage 1 x1, x2, y1, y2, then stage 2 x1, x2, y1, y2. */
    private var state = DoubleArray(0)
    private var sums = DoubleArray(0)
    private var frames = 0
    private var segmentFrames = 1

    private var b0 = 0.0; private var b1 = 0.0; private var b2 = 0.0
    private var a1 = 0.0; private var a2 = 0.0
    private var c1 = 0.0; private var c2 = 0.0

    /** A new stretch of audio: the filters start again, a partial segment is dropped. */
    fun startSpan() {
        state.fill(0.0)
        sums.fill(0.0)
        frames = 0
    }

    fun add(
        pcm: Pcm,
        bufferFrames: Int,
        channels: Int,
        rate: Int,
        bufferUs: Long,
        fromUs: Long,
        toUs: Long,
    ) {
        if (rate != this.rate || channels != this.channels) configure(rate, channels)
        val frameUs = 1_000_000.0 / rate
        for (frame in 0 until bufferFrames) {
            val timeUs = bufferUs + (frame * frameUs).toLong()
            if (timeUs >= toUs) break
            if (timeUs < fromUs) continue
            val base = frame * channels
            for (c in 0 until channels) {
                var x = pcm.sample(base + c)
                if (!x.isFinite()) x = 0.0
                val y = filter(c * 8, x)
                sums[c] += y * y
            }
            if (++frames == segmentFrames) emit()
        }
    }

    /** The power of each whole segment, in order. */
    fun powers(): DoubleArray = powers.copyOf(count)

    private fun filter(s: Int, x: Double): Double {
        val st = state
        val y = b0 * x + b1 * st[s] + b2 * st[s + 1] - a1 * st[s + 2] - a2 * st[s + 3]
        st[s + 1] = st[s]; st[s] = x
        st[s + 3] = st[s + 2]; st[s + 2] = y
        // The high pass's numerator is 1, -2, 1.
        val z = y - 2 * st[s + 4] + st[s + 5] - c1 * st[s + 6] - c2 * st[s + 7]
        st[s + 5] = st[s + 4]; st[s + 4] = y
        st[s + 7] = st[s + 6]; st[s + 6] = z
        return z
    }

    private fun emit() {
        var z = 0.0
        for (c in 0 until channels) z += weights[c] * sums[c] / frames
        if (count == powers.size) powers = powers.copyOf(count * 2)
        powers[count++] = z
        sums.fill(0.0)
        frames = 0
    }

    /** The K filter for [rate] (libebur128's formulas: BS.1770's coefficients at 48 kHz). */
    private fun configure(rate: Int, channels: Int) {
        this.rate = rate
        this.channels = channels
        weights = when (channels) {
            1 -> doubleArrayOf(2.0)
            6 -> doubleArrayOf(1.0, 1.0, 1.0, 0.0, 1.41, 1.41)
            8 -> doubleArrayOf(1.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.41, 1.41)
            else -> DoubleArray(channels) { 1.0 }
        }
        state = DoubleArray(channels * 8)
        sums = DoubleArray(channels)
        frames = 0
        segmentFrames = (rate * segmentUs / 1_000_000L).toInt().coerceAtLeast(1)

        run {
            val f0 = 1681.974450955533
            val gain = 3.999843853973347
            val q = 0.7071752369554196
            val k = tan(PI * f0 / rate)
            val vh = 10.0.pow(gain / 20)
            val vb = vh.pow(0.4996667741545416)
            val a0 = 1 + k / q + k * k
            b0 = (vh + vb * k / q + k * k) / a0
            b1 = 2 * (k * k - vh) / a0
            b2 = (vh - vb * k / q + k * k) / a0
            a1 = 2 * (k * k - 1) / a0
            a2 = (1 - k / q + k * k) / a0
        }
        run {
            val f0 = 38.13547087602444
            val q = 0.5003270373238773
            val k = tan(PI * f0 / rate)
            val a0 = 1 + k / q + k * k
            c1 = 2 * (k * k - 1) / a0
            c2 = (1 - k / q + k * k) / a0
        }
    }
}
