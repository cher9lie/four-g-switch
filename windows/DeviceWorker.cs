using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace FourGSwitch;

// SerialPort.Open, Dispose and even driver enumeration can block outside the AT timer.
// One short-lived worker owns the handles. Never abandon a task that can still write.
static class DeviceWorker {
    static readonly JsonSerializerOptions Json = new() { IncludeFields = true };
    public static int Serve(string command) {
        using var output = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)) { AutoFlush = true };
        void Send(string kind, string text) => output.WriteLine(kind + JsonSerializer.Serialize(text));
        try {
            using var lease = new Mutex(true, @"Local\FourGSwitch.Device.v3", out bool owner);
            if (!owner) throw new IOException("上一项网卡操作仍未退出，请稍后刷新。");
            if (command == "test-stall") { Thread.Sleep(30000); return 1; }
            State result = command switch {
                "test-read" => new State { Mode=1, Auto=1, Port="TEST" },
                "read" => Modem.Read(),
                "windows" => Modem.Switch(0, text => Send("P", text)),
                "apple" => Modem.Switch(1, text => Send("P", text)),
                _ => throw new ArgumentException("未知操作")
            };
            output.WriteLine("S" + JsonSerializer.Serialize(result, Json));
            return 0;
        } catch (Exception e) {
            Send("E", e.Message);
            return 1;
        }
    }

    public static Task<State> Read() => Run("read", 12000, null);
    public static Task<State> Switch(int target, Action<string> progress) =>
        Run(target == 0 ? "windows" : "apple", 120000, progress);

    static async Task<State> Run(string command, int timeoutMs, Action<string> progress) {
        using var process = new Process {
            StartInfo = new ProcessStartInfo(Environment.ProcessPath) {
                UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true,
                StandardOutputEncoding = Encoding.UTF8, ArgumentList = { "--device-worker", command }
            }
        };
        using var deadline = new CancellationTokenSource(timeoutMs);
        var token = deadline.Token;
        process.Start();
        // Anonymous pipe reads can ignore cancellation on Windows. Terminate the
        // worker independently so a wedged serial driver cannot hold the pipe open.
        using var watchdog = token.Register(() => {
            try { process.Kill(); } catch (InvalidOperationException) {} catch (System.ComponentModel.Win32Exception) {}
        });
        try {
            State state = null;
            string error = null;
            while (await process.StandardOutput.ReadLineAsync(token).AsTask().WaitAsync(token).ConfigureAwait(false) is string line) {
                if (line.StartsWith("P")) progress?.Invoke(JsonSerializer.Deserialize<string>(line[1..]));
                else if (line.StartsWith("E")) error = JsonSerializer.Deserialize<string>(line[1..]);
                else if (line.StartsWith("S")) state = JsonSerializer.Deserialize<State>(line[1..], Json);
            }
            await process.WaitForExitAsync(token).ConfigureAwait(false);
            if (process.ExitCode != 0 || state == null || error != null)
                throw new IOException(error ?? "网卡操作意外结束，请刷新确认。");
            return state;
        } catch (Exception) when (token.IsCancellationRequested) {
            throw new TimeoutException("操作超时，结果未确认。请保持连接，稍后刷新。");
        } finally {
            if (!process.HasExited) {
                try { process.Kill(); } catch (InvalidOperationException) {}
                process.WaitForExit(1500);
            }
        }
    }

    public static void SelfTest() {
        try {
            Run("test-stall", 1000, null).GetAwaiter().GetResult();
            throw new Exception("Missing worker timeout");
        } catch (TimeoutException) {}
        var state = Run("test-read", 10000, null).GetAwaiter().GetResult();
        if (state.Port != "TEST" || state.Mode != 1 || state.Auto != 1) throw new Exception("Worker recovery failed");
    }
}
