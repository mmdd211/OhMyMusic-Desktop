using System;
using System.Threading;
using NAudio.Wave;

public static class ProbeLoopback
{
    public static string Capture(int seconds)
    {
        using (var capture = new WasapiLoopbackCapture())
        {
            var format = capture.WaveFormat;
            if (format.BitsPerSample != 32) throw new InvalidOperationException("Expected 32-bit shared audio");

            long frames = 0;
            double targetReal = 0, targetImaginary = 0;
            double controlReal = 0, controlImaginary = 0;
            double peak = 0;
            var gate = new object();
            capture.DataAvailable += (sender, data) =>
            {
                lock (gate)
                {
                    for (int offset = 0; offset + format.BlockAlign <= data.BytesRecorded; offset += format.BlockAlign)
                    {
                        float sample = BitConverter.ToSingle(data.Buffer, offset);
                        if (!float.IsFinite(sample)) continue;
                        double time = (double)frames / format.SampleRate;
                        double target = 2 * Math.PI * 523.25 * time;
                        double control = 2 * Math.PI * 711 * time;
                        targetReal += sample * Math.Cos(target);
                        targetImaginary += sample * Math.Sin(target);
                        controlReal += sample * Math.Cos(control);
                        controlImaginary += sample * Math.Sin(control);
                        peak = Math.Max(peak, Math.Abs(sample));
                        frames++;
                    }
                }
            };
            capture.StartRecording();
            Thread.Sleep(TimeSpan.FromSeconds(seconds));
            capture.StopRecording();
            lock (gate)
            {
                if (frames == 0) throw new InvalidOperationException("WASAPI delivered no frames");
                double target = 2 * Math.Sqrt(targetReal * targetReal + targetImaginary * targetImaginary) / frames;
                double control = 2 * Math.Sqrt(controlReal * controlReal + controlImaginary * controlImaginary) / frames;
                if (target < 0.00005 || target < control * 3)
                    throw new InvalidOperationException($"Expected signal not present. frames={frames}, target={target:g4}, control={control:g4}, peak={peak:g4}");
                return $"Captured {frames} frames at {format.SampleRate} Hz; fixture amplitude {target:g4}; control {control:g4}; peak {peak:g4}";
            }
        }
    }
}
