using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using Forms=System.Windows.Forms;

namespace FourGSwitch;

sealed class Updates : IDisposable {
    const string Repo = "cher9lie/four-g-switch";
    static readonly string DirectoryPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"FourGSwitch");
    static readonly string Disabled = Path.Combine(DirectoryPath,"updates.disabled");
    static readonly string Stamp = Path.Combine(DirectoryPath,"updates.checked");
    internal static readonly string Current = typeof(Updates).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>().InformationalVersion.Split('+')[0];
    readonly Forms.Timer timer = new() { Interval=3600000 };
    readonly Forms.ToolStripMenuItem check = new("检查更新");
    readonly Forms.ToolStripMenuItem download = new("查看新版") { Visible=false };
    readonly Forms.ToolStripMenuItem automatic = new("自动检查更新") { Checked=!File.Exists(Disabled), CheckOnClick=true };
    readonly Forms.NotifyIcon tray;
    bool checking, disposed;
    string latest;

    public Updates(Forms.ContextMenuStrip menu, Forms.NotifyIcon tray) {
        this.tray=tray;
        menu.Items.Add(download);menu.Items.Add(check);menu.Items.Add(automatic);
        check.Click+=async (_,_)=>await Check(true);
        download.Click+=(_,_)=>Open();
        automatic.Click+=async (_,_)=> {
            try {
                Directory.CreateDirectory(DirectoryPath);
                if(automatic.Checked) File.Delete(Disabled);
                else File.WriteAllText(Disabled,"");
            } catch { automatic.Checked=!File.Exists(Disabled); Notify("无法保存更新偏好"); }
            if(automatic.Checked) await Check(false);
        };
        timer.Tick+=async (_,_)=>await Check(false);
        tray.BalloonTipClicked+=OnClick;
    }
    void OnClick(object sender, EventArgs e) { if(latest!=null) Open(); }
    void Open() {
        try { Process.Start(new ProcessStartInfo($"https://github.com/{Repo}/releases/tag/{latest}") { UseShellExecute=true }); }
        catch { Notify("无法打开浏览器，请前往 GitHub Releases。"); }
    }
    void Notify(string text) { if(!disposed)tray.ShowBalloonTip(5000,"4G 网卡开关",text,Forms.ToolTipIcon.Info); }
    public async void Start() { timer.Start(); await Check(false); }

    static Version Parse(string tag) {
        var m=Regex.Match(tag,@"\Av?([0-9]{1,8})\.([0-9]{1,8})\.([0-9]{1,8})(?:-beta\.([0-9]{1,8}))?\z");
        if(!m.Success)return null;
        return new Version(int.Parse(m.Groups[1].Value),int.Parse(m.Groups[2].Value),int.Parse(m.Groups[3].Value),
            m.Groups[4].Success ? int.Parse(m.Groups[4].Value) : int.MaxValue);
    }
    internal static string SelectRelease(string json,string current,string arch) {
        var best=Parse(current) ?? throw new FormatException();
        string tag=null;
        using var doc=JsonDocument.Parse(json);
        foreach(var item in doc.RootElement.EnumerateArray()) {
            if(item.GetProperty("draft").GetBoolean())continue;
            var candidate=item.GetProperty("tag_name").GetString();
            if(candidate==null || !candidate.StartsWith("v"))continue;
            var version=Parse(candidate);
            if(version==null || version<=best)continue;
            if(!current.Contains("-beta.") && (item.GetProperty("prerelease").GetBoolean() || candidate.Contains("-beta."))) continue;
            string file=$"FourGSwitch-{candidate[1..]}-win-{arch}.zip";
            if(!item.GetProperty("assets").EnumerateArray().Any(a=>a.GetProperty("name").GetString()==file))continue;
            tag=candidate;best=version;
        }
        return tag;
    }
    async Task Check(bool manual) {
        if(disposed || checking || (!manual && !automatic.Checked))return;
        checking=true;
        try {
            var age=DateTime.UtcNow-File.GetLastWriteTimeUtc(Stamp);
            if(!manual && age.TotalHours>=0 && age.TotalHours<24) {
                latest=File.ReadAllText(Stamp);
                if(Parse(latest)==null || !latest.StartsWith("v") || Parse(latest)<=Parse(Current)
                   || (!Current.Contains("-beta.") && latest.Contains("-beta.")))latest=null;
                return;
            }
            check.Enabled=false;
            using var client=new HttpClient { Timeout=TimeSpan.FromSeconds(10),MaxResponseContentBufferSize=2097152 };
            client.DefaultRequestHeaders.UserAgent.ParseAdd("FourGSwitch/"+Current);
            string json=await client.GetStringAsync($"https://api.github.com/repos/{Repo}/releases?per_page=30");
            if(disposed || (!manual && !automatic.Checked))return;
            latest=SelectRelease(json,Current,RuntimeInformation.ProcessArchitecture==Architecture.Arm64?"arm64":"x64");
            if(latest!=null)Notify($"发现新版 {latest}，点击查看下载。");
            else if(manual)Notify("当前已是最新可用版本 "+Current);
            Directory.CreateDirectory(DirectoryPath);
            File.WriteAllText(Stamp,latest??"");
        } catch { if(manual)Notify("检查更新失败，请检查网络后重试。"); }
        finally {
            checking=false;
            if(!disposed) { check.Enabled=true;download.Visible=latest!=null;download.Text="查看新版 "+latest; }
        }
    }
    public void Dispose() { disposed=true; timer.Dispose();tray.BalloonTipClicked-=OnClick; }
    public static void SelfTest() {
        const string data="""[{"tag_name":"v3.0.0-beta.10","draft":false,"prerelease":true,"assets":[{"name":"FourGSwitch-3.0.0-beta.10-win-x64.zip"}]}]""";
        if(SelectRelease(data,"3.0.0-beta.9","x64")==null || SelectRelease(data,"3.0.0","x64")!=null ||
           SelectRelease(data,"2.0.0","x64")!=null || SelectRelease(data,"3.0.0-beta.3","arm64")!=null ||
           Parse("v3.0.0")<=Parse("v3.0.0-beta.10") || Parse("v3.0.0/other")!=null)
            throw new Exception("Update selection failed");
    }
}
