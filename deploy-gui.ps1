param([string]$RootPath)

# ------------------------------------------------------------------
#  GitHub Pages Deploy GUI
#  Launched by Deploy-GUI.bat
# ------------------------------------------------------------------

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($RootPath)) { $RootPath = (Get-Location).Path }
$Root = (Resolve-Path -LiteralPath $RootPath).Path
$DocsDir = Join-Path $Root 'docs'
$OfflineDir = Join-Path $Root '_offline'

# ---------- High DPI awareness (per-monitor v2, with fallbacks) ----------
try {
    Add-Type -Namespace DpiHelper -Name Native -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool SetProcessDpiAwarenessContext(System.IntPtr value);
[System.Runtime.InteropServices.DllImport("shcore.dll")]
public static extern int SetProcessDpiAwareness(int value);
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool SetProcessDPIAware();
'@ -ErrorAction Stop
    $ok = $false
    try { $ok = [DpiHelper.Native]::SetProcessDpiAwarenessContext([IntPtr](-4)) } catch { }
    if (-not $ok) { try { [void][DpiHelper.Native]::SetProcessDpiAwareness(2) } catch { } }
    if (-not $ok) { try { [void][DpiHelper.Native]::SetProcessDPIAware() } catch { } }
} catch { }

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# ---------- Helpers ----------

function Get-SiteBaseUrl {
    param([string]$Repo)
    try {
        $url = (& git -C $Repo config --get remote.origin.url) 2>$null
    } catch { $url = $null }
    if ([string]::IsNullOrWhiteSpace($url)) { return $null }
    $url = $url.Trim()
    $user = $null; $name = $null
    if ($url -match '^https?://[^/]*github\.com/([^/]+)/([^/]+?)(\.git)?/?$') {
        $user = $matches[1]; $name = $matches[2]
    } elseif ($url -match '^git@github\.com:([^/]+)/([^/]+?)(\.git)?/?$') {
        $user = $matches[1]; $name = $matches[2]
    }
    if (-not $user) { return $null }
    if ($name -ieq "$user.github.io") { return "https://$user.github.io/" }
    return "https://$user.github.io/$name/"
}

function Get-HtmlTitle {
    param([string]$Path)
    try {
        $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        if ($raw -match '(?is)<title>(.*?)</title>') { return $matches[1].Trim() }
    } catch { }
    return [System.IO.Path]::GetFileNameWithoutExtension($Path)
}

$Global:SiteBase = Get-SiteBaseUrl -Repo $Root

# ---------- UI ----------

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="GitHub Pages 發布工具"
        Width="960" Height="720" MinWidth="720" MinHeight="560"
        WindowStartupLocation="CenterScreen"
        Background="#E4E7E1"
        TextOptions.TextFormattingMode="Ideal"
        UseLayoutRounding="True"
        FontFamily="Microsoft JhengHei UI, Microsoft JhengHei, Segoe UI, sans-serif"
        FontSize="14">
  <Window.Resources>
    <SolidColorBrush x:Key="Ink"   Color="#171C16"/>
    <SolidColorBrush x:Key="Muted" Color="#5C645A"/>
    <SolidColorBrush x:Key="Rule"  Color="#C3C9BF"/>
    <SolidColorBrush x:Key="Card"  Color="#F6F7F3"/>

    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Padding" Value="18,10"/>
      <Setter Property="Foreground" Value="#F6F7F3"/>
      <Setter Property="Background" Value="#171C16"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="8"
                    SnapsToDevicePixels="True">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.85"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.35"/>
                <Setter Property="Cursor" Value="Arrow"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BtnGhost" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#00000000"/>
      <Setter Property="Foreground" Value="#171C16"/>
      <Setter Property="FontWeight" Value="Normal"/>
      <Setter Property="Padding" Value="12,7"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="#00000000" BorderBrush="#C3C9BF" BorderThickness="1"
                    CornerRadius="8" SnapsToDevicePixels="True">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#DDE1D9"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnSmall" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#2A5D34"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="#00000000" BorderBrush="#B8C9B8" BorderThickness="1"
                    CornerRadius="6" Padding="9,4" SnapsToDevicePixels="True">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#2A5D34"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BtnDanger" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#8C3A32"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="#00000000" BorderBrush="#D8C2BF" BorderThickness="1"
                    CornerRadius="6" Padding="9,4" SnapsToDevicePixels="True">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#8C3A32"/>
                <Setter Property="Foreground" Value="White"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.3"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Margin="28,24,28,24">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Header -->
    <StackPanel Grid.Row="0" Margin="0,0,0,18">
      <TextBlock Text="GITHUB PAGES" FontFamily="Consolas" FontSize="11"
                 Foreground="{StaticResource Muted}" Margin="0,0,0,4"/>
      <TextBlock Text="發布工具" FontSize="30" FontWeight="Bold"
                 Foreground="{StaticResource Ink}"/>
      <TextBlock x:Name="TxtSite" FontFamily="Consolas" FontSize="12"
                 Foreground="{StaticResource Muted}" Margin="0,8,0,0"
                 TextWrapping="Wrap"/>
    </StackPanel>

    <!-- Pick area -->
    <Border Grid.Row="1" x:Name="DropZone" Background="{StaticResource Card}"
            BorderBrush="{StaticResource Rule}" BorderThickness="1.5"
            CornerRadius="12" Padding="24" Margin="0,0,0,16" AllowDrop="True">
      <StackPanel HorizontalAlignment="Center">
        <TextBlock x:Name="TxtDrop" Text="選擇要發布的 HTML 檔案"
                   FontSize="16" FontWeight="SemiBold" HorizontalAlignment="Center"
                   Foreground="{StaticResource Ink}"/>
        <TextBlock Text="檔案會被複製到 docs\ 資料夾，也可以直接把檔案拖到這裡"
                   FontSize="12" Foreground="{StaticResource Muted}"
                   HorizontalAlignment="Center" Margin="0,6,0,14"/>
        <Button x:Name="BtnPick" Style="{StaticResource Btn}" Content="選擇 HTML 檔案…"
                HorizontalAlignment="Center"/>
      </StackPanel>
    </Border>

    <!-- Body -->
    <Grid Grid.Row="2">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="14"/>
        <ColumnDefinition Width="1.15*"/>
      </Grid.ColumnDefinitions>

      <Border Grid.Column="0" Background="{StaticResource Card}"
              BorderBrush="{StaticResource Rule}" BorderThickness="1" CornerRadius="12">
        <DockPanel Margin="16,14,16,14">
          <StackPanel DockPanel.Dock="Top" Margin="0,0,0,10">
            <TextBlock Text="頁面清單" FontWeight="SemiBold" Foreground="{StaticResource Ink}"/>
            <TextBlock Text="點標題可開啟頁面。下架不會刪檔案，只是移到 _offline\ 資料夾，隨時可放回來"
                       FontSize="11" Foreground="{StaticResource Muted}"
                       TextWrapping="Wrap" Margin="0,3,0,0"/>
          </StackPanel>
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <ItemsControl x:Name="LstFiles">
              <ItemsControl.ItemTemplate>
                <DataTemplate>
                  <Border BorderBrush="#DDE1D9" BorderThickness="0,0,0,1" Padding="0,9">
                    <Grid>
                      <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                      </Grid.ColumnDefinitions>
                      <StackPanel Grid.Column="0">
                        <StackPanel Orientation="Horizontal">
                          <Border Background="{Binding BadgeColor}" CornerRadius="4"
                                  Padding="6,2" Margin="0,0,8,0" VerticalAlignment="Center">
                            <TextBlock Text="{Binding Badge}" FontSize="10" FontWeight="Bold"
                                       Foreground="White"/>
                          </Border>
                          <TextBlock TextTrimming="CharacterEllipsis" VerticalAlignment="Center"
                                     FontWeight="SemiBold">
                            <Hyperlink NavigateUri="{Binding OpenUrl}"
                                       ToolTip="{Binding OpenTip}"
                                       Foreground="{StaticResource Ink}"
                                       TextDecorations="{x:Null}">
                              <Hyperlink.Style>
                                <Style TargetType="Hyperlink">
                                  <Setter Property="Cursor" Value="Hand"/>
                                  <Style.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                      <Setter Property="Foreground" Value="#2A5D34"/>
                                      <Setter Property="TextDecorations" Value="Underline"/>
                                    </Trigger>
                                  </Style.Triggers>
                                </Style>
                              </Hyperlink.Style>
                              <Run Text="{Binding Title, Mode=OneWay}"/>
                            </Hyperlink>
                          </TextBlock>
                        </StackPanel>
                        <TextBlock Text="{Binding Name}" FontFamily="Consolas" FontSize="11"
                                   Foreground="#5C645A" Margin="0,3,0,0"
                                   TextTrimming="CharacterEllipsis"/>
                      </StackPanel>
                      <StackPanel Grid.Column="1" Orientation="Horizontal"
                                  VerticalAlignment="Center" Margin="10,0,0,0">
                        <Button Style="{StaticResource BtnDanger}" Content="下架"
                                Tag="{Binding Name}" Visibility="{Binding VisOnline}"
                                ToolTip="從網站移除，但檔案會保留在 _offline\ 資料夾"/>
                        <Button Style="{StaticResource BtnSmall}" Content="重新上架"
                                Tag="{Binding Name}" Visibility="{Binding VisOffline}"
                                ToolTip="放回 docs\ 並重新發布"/>
                      </StackPanel>
                    </Grid>
                  </Border>
                </DataTemplate>
              </ItemsControl.ItemTemplate>
            </ItemsControl>
          </ScrollViewer>
        </DockPanel>
      </Border>

      <Border Grid.Column="2" Background="{StaticResource Card}"
              BorderBrush="{StaticResource Rule}" BorderThickness="1" CornerRadius="12">
        <DockPanel Margin="16,14,16,14">
          <Grid DockPanel.Dock="Top" Margin="0,0,0,10">
            <TextBlock Text="發布結果" FontWeight="SemiBold" Foreground="{StaticResource Ink}"
                       VerticalAlignment="Center"/>
            <Button x:Name="BtnCopyAll" Style="{StaticResource BtnGhost}" Content="複製全部網址"
                    HorizontalAlignment="Right" FontSize="12" IsEnabled="False"/>
          </Grid>
          <ScrollViewer x:Name="ScrLog" VerticalScrollBarVisibility="Auto">
            <StackPanel>
              <TextBox x:Name="TxtLog" IsReadOnly="True" BorderThickness="0"
                       Background="Transparent" FontFamily="Consolas" FontSize="12"
                       TextWrapping="Wrap" Foreground="#3A403A"
                       Text="準備就緒。"/>
              <ItemsControl x:Name="LstUrls" Margin="0,12,0,0">
                <ItemsControl.ItemTemplate>
                  <DataTemplate>
                    <Border Background="#E9ECE5" CornerRadius="8" Padding="10,8" Margin="0,0,0,7">
                      <StackPanel>
                        <TextBlock Text="{Binding Title}" FontWeight="SemiBold" FontSize="12"
                                   TextTrimming="CharacterEllipsis"/>
                        <TextBox Text="{Binding Url, Mode=OneWay}" IsReadOnly="True"
                                 BorderThickness="0" Background="Transparent"
                                 FontFamily="Consolas" FontSize="11.5" Foreground="#2A5D34"
                                 Padding="0" Margin="0,4,0,0" TextWrapping="Wrap"/>
                      </StackPanel>
                    </Border>
                  </DataTemplate>
                </ItemsControl.ItemTemplate>
              </ItemsControl>
            </StackPanel>
          </ScrollViewer>
        </DockPanel>
      </Border>
    </Grid>

    <!-- Footer -->
    <Grid Grid.Row="3" Margin="0,18,0,0">
      <StackPanel Orientation="Horizontal">
        <Button x:Name="BtnRefresh" Style="{StaticResource BtnGhost}" Content="重新整理"/>
        <Button x:Name="BtnOpenFolder" Style="{StaticResource BtnGhost}" Content="開啟 docs 資料夾" Margin="8,0,0,0"/>
        <Button x:Name="BtnOpenSite" Style="{StaticResource BtnGhost}" Content="開啟網站" Margin="8,0,0,0"/>
        <Button x:Name="BtnWipe" Style="{StaticResource BtnDanger}" Content="清除所有歷史紀錄…"
                Margin="20,0,0,0" ToolTip="把 Git 歷史整個重來，舊的 commit 全部消失"/>
      </StackPanel>
      <Button x:Name="BtnPublish" Style="{StaticResource Btn}" Content="發布到網站"
              HorizontalAlignment="Right" Padding="30,12" FontSize="15"/>
    </Grid>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$win = [Windows.Markup.XamlReader]::Load($reader)

$TxtSite      = $win.FindName('TxtSite')
$DropZone     = $win.FindName('DropZone')
$TxtDrop      = $win.FindName('TxtDrop')
$BtnPick      = $win.FindName('BtnPick')
$LstFiles     = $win.FindName('LstFiles')
$TxtLog       = $win.FindName('TxtLog')
$LstUrls      = $win.FindName('LstUrls')
$BtnCopyAll   = $win.FindName('BtnCopyAll')
$BtnPublish   = $win.FindName('BtnPublish')
$BtnRefresh   = $win.FindName('BtnRefresh')
$BtnOpenFolder= $win.FindName('BtnOpenFolder')
$BtnOpenSite  = $win.FindName('BtnOpenSite')
$BtnWipe      = $win.FindName('BtnWipe')

$Global:NewFiles     = New-Object System.Collections.Generic.HashSet[string]
$Global:RemovedFiles = New-Object System.Collections.Generic.List[string]

function Write-Log {
    param([string]$Text, [switch]$Append)
    if ($Append) { $TxtLog.Text = $TxtLog.Text + "`r`n" + $Text }
    else { $TxtLog.Text = $Text }
    try { $win.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::Render, [Action]{}) } catch { }
}

function Ensure-Dirs {
    if (-not (Test-Path -LiteralPath $DocsDir))    { New-Item -ItemType Directory -Path $DocsDir | Out-Null }
    if (-not (Test-Path -LiteralPath $OfflineDir)) { New-Item -ItemType Directory -Path $OfflineDir | Out-Null }
    # _offline\ must never be published
    $gi = Join-Path $Root '.gitignore'
    $lines = @()
    if (Test-Path -LiteralPath $gi) { $lines = @(Get-Content -LiteralPath $gi -Encoding UTF8) }
    if ($lines -notcontains '_offline/') {
        $lines += '_offline/'
        # write without BOM - a BOM would break the first .gitignore pattern
        [System.IO.File]::WriteAllLines($gi, [string[]]$lines,
            (New-Object System.Text.UTF8Encoding($false)))
    }
}

function Refresh-FileList {
    Ensure-Dirs
    $vis   = [System.Windows.Visibility]::Visible
    $coll  = [System.Windows.Visibility]::Collapsed
    $items = New-Object System.Collections.ObjectModel.ObservableCollection[object]

    $online = Get-ChildItem -LiteralPath $DocsDir -Filter *.html -File |
              Where-Object { $_.Name -ne 'index.html' } |
              Sort-Object LastWriteTime -Descending
    foreach ($f in $online) {
        $isNew = $Global:NewFiles.Contains($f.Name)
        if ($Global:SiteBase -and -not $isNew) {
            $open = $Global:SiteBase + [uri]::EscapeDataString($f.Name)
            $tip  = "在瀏覽器開啟線上頁面`n$open"
        } else {
            $open = ([uri]$f.FullName).AbsoluteUri
            $tip  = "還沒發布，先開啟本機檔案預覽"
        }
        $items.Add([pscustomobject]@{
            Name       = $f.Name
            Title      = (Get-HtmlTitle -Path $f.FullName)
            Badge      = $(if ($isNew) { '新增' } else { '已在站上' })
            BadgeColor = $(if ($isNew) { '#2A5D34' } else { '#8A9186' })
            OpenUrl    = $open
            OpenTip    = $tip
            VisOnline  = $vis
            VisOffline = $coll
        })
    }

    $offline = Get-ChildItem -LiteralPath $OfflineDir -Filter *.html -File |
               Sort-Object LastWriteTime -Descending
    foreach ($f in $offline) {
        $items.Add([pscustomobject]@{
            Name       = $f.Name
            Title      = (Get-HtmlTitle -Path $f.FullName)
            Badge      = '已下架'
            BadgeColor = '#B08A3E'
            OpenUrl    = ([uri]$f.FullName).AbsoluteUri
            OpenTip    = "已下架，開啟本機檔案預覽"
            VisOnline  = $coll
            VisOffline = $vis
        })
    }

    $LstFiles.ItemsSource = $items
    return $online.Count
}

function Add-HtmlFiles {
    param([string[]]$Paths)
    $added = 0; $skipped = @()
    foreach ($p in $Paths) {
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        if ([System.IO.Path]::GetExtension($p) -notmatch '^\.html?$') {
            $skipped += [System.IO.Path]::GetFileName($p); continue
        }
        $name = [System.IO.Path]::GetFileName($p)
        if ($name -ieq 'index.html') { $skipped += "$name (保留檔名)"; continue }
        $dest = Join-Path $DocsDir $name
        if ((Test-Path -LiteralPath $dest) -and
            ((Resolve-Path -LiteralPath $dest).Path -ne (Resolve-Path -LiteralPath $p).Path)) {
            $r = [System.Windows.MessageBox]::Show(
                "docs\ 裡已經有『$name』。要覆蓋嗎？", "檔案已存在",
                [System.Windows.MessageBoxButton]::YesNo,
                [System.Windows.MessageBoxImage]::Question)
            if ($r -ne [System.Windows.MessageBoxResult]::Yes) { continue }
        }
        if ((Resolve-Path -LiteralPath $p).Path -ne $dest) {
            Copy-Item -LiteralPath $p -Destination $dest -Force
        }
        [void]$Global:NewFiles.Add($name)
        $added++
    }
    [void](Refresh-FileList)
    $msg = "已加入 $added 個檔案到 docs\。"
    if ($skipped.Count -gt 0) { $msg += "`r`n略過：" + ($skipped -join '、') }
    Write-Log $msg
}

function Invoke-Git {
    param([string[]]$GitArgs)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $out = & git -C $Root @GitArgs 2>&1 | Out-String
    $code = $LASTEXITCODE
    $ErrorActionPreference = $old
    return [pscustomobject]@{ Output = $out.TrimEnd(); Code = $code }
}

# ---------- Init ----------

if ($Global:SiteBase) {
    $TxtSite.Text = "網站  $Global:SiteBase`n資料夾  $Root"
} else {
    $TxtSite.Text = "尚未偵測到 GitHub 遠端位址，請先執行 setup.bat`n資料夾  $Root"
    $BtnOpenSite.IsEnabled = $false
}
[void](Refresh-FileList)

# ---------- Events ----------

$LstFiles.AddHandler(
    [System.Windows.Documents.Hyperlink]::RequestNavigateEvent,
    [System.Windows.Navigation.RequestNavigateEventHandler]{
        param($s, $e)
        try {
            $u = $e.Uri.AbsoluteUri
            if ($u -match '^file:') { Start-Process ([uri]$u).LocalPath }
            else { Start-Process $u }
        } catch {
            Write-Log ("[錯誤] 無法開啟：" + $_.Exception.Message)
        }
        $e.Handled = $true
    })

$LstFiles.AddHandler(
    [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{
        param($s, $e)
        $btn = $e.OriginalSource
        if (-not ($btn -is [System.Windows.Controls.Button])) { $btn = $e.Source }
        if (-not ($btn -is [System.Windows.Controls.Button])) { return }
        $name = [string]$btn.Tag
        if ([string]::IsNullOrWhiteSpace($name)) { return }

        $action = [string]$btn.Content
        Ensure-Dirs

        try {
            if ($action -eq '下架') {
                $src = Join-Path $DocsDir $name
                $dst = Join-Path $OfflineDir $name
                if (-not (Test-Path -LiteralPath $src)) { Write-Log "找不到檔案：$name"; return }
                if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Force }
                Move-Item -LiteralPath $src -Destination $dst -Force

                [void]$Global:NewFiles.Remove($name)
                if (-not $Global:RemovedFiles.Contains($name)) { [void]$Global:RemovedFiles.Add($name) }
                [void](Refresh-FileList)
                Write-Log ("已下架（檔案沒有刪掉）：" + ($Global:RemovedFiles -join '、') +
                           "`r`n檔案已移到 _offline\ 資料夾，隨時可以按『重新上架』放回去。" +
                           "`r`n`r`n網站還沒更新。按右下角『發布到網站』才會真正生效。")
            }
            else {
                $src = Join-Path $OfflineDir $name
                $dst = Join-Path $DocsDir $name
                if (-not (Test-Path -LiteralPath $src)) { Write-Log "找不到檔案：$name"; return }
                if (Test-Path -LiteralPath $dst) {
                    $r = [System.Windows.MessageBox]::Show(
                        "docs\ 裡已經有同名的『$name』。要用 _offline\ 這一份覆蓋嗎？",
                        "檔案已存在",
                        [System.Windows.MessageBoxButton]::YesNo,
                        [System.Windows.MessageBoxImage]::Question)
                    if ($r -ne [System.Windows.MessageBoxResult]::Yes) { return }
                    Remove-Item -LiteralPath $dst -Force
                }
                Move-Item -LiteralPath $src -Destination $dst -Force

                [void]$Global:RemovedFiles.Remove($name)
                [void]$Global:NewFiles.Add($name)
                [void](Refresh-FileList)
                Write-Log ("已放回 docs\：$name" +
                           "`r`n`r`n網站還沒更新。按右下角『發布到網站』才會上線。")
            }
        } catch {
            Write-Log ("[錯誤] " + $_.Exception.Message)
        }
    })

$BtnPick.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "選擇要發布的 HTML 檔案"
    $dlg.Filter = "HTML 檔案 (*.html;*.htm)|*.html;*.htm|所有檔案 (*.*)|*.*"
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        Add-HtmlFiles -Paths $dlg.FileNames
    }
})

$DropZone.Add_DragOver({
    param($s, $e)
    if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) {
        $e.Effects = [Windows.DragDropEffects]::Copy
    } else {
        $e.Effects = [Windows.DragDropEffects]::None
    }
    $e.Handled = $true
})

$DropZone.Add_Drop({
    param($s, $e)
    if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) {
        Add-HtmlFiles -Paths ([string[]]$e.Data.GetData([Windows.DataFormats]::FileDrop))
    }
    $e.Handled = $true
})

$BtnRefresh.Add_Click({
    $n = Refresh-FileList
    Write-Log "docs\ 內目前有 $n 個頁面。"
})

$BtnOpenFolder.Add_Click({
    if (-not (Test-Path -LiteralPath $DocsDir)) { New-Item -ItemType Directory -Path $DocsDir | Out-Null }
    Start-Process explorer.exe $DocsDir
})

$BtnOpenSite.Add_Click({
    if ($Global:SiteBase) { Start-Process $Global:SiteBase }
})

function Show-WipeConfirm {
    $dxaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="清除所有歷史紀錄" Width="620" SizeToContent="Height"
        WindowStartupLocation="CenterOwner" ResizeMode="NoResize"
        Background="#E4E7E1" UseLayoutRounding="True"
        FontFamily="Microsoft JhengHei UI, Microsoft JhengHei, Segoe UI, sans-serif"
        FontSize="13">
  <StackPanel Margin="26,22,26,22">
    <TextBlock Text="這個動作無法復原" FontSize="21" FontWeight="Bold" Foreground="#8C3A32"/>
    <Border Background="#F6F7F3" BorderBrush="#C3C9BF" BorderThickness="1"
            CornerRadius="10" Padding="16" Margin="0,14,0,0">
      <StackPanel>
        <TextBlock TextWrapping="Wrap" LineHeight="21" Text="會做的事："/>
        <TextBlock TextWrapping="Wrap" LineHeight="21" Margin="0,6,0,0" Foreground="#3A403A"
                   Text="1. 把 docs\ 目前的內容重新打包成一個全新的 commit&#10;2. 刪掉本機所有舊的 commit 紀錄&#10;3. 用強制推送覆蓋 GitHub 上的分支&#10;4. 清理本機殘留的 Git 物件"/>
        <TextBlock TextWrapping="Wrap" LineHeight="21" Margin="0,14,0,0" FontWeight="SemiBold"
                   Text="網站內容不會變。消失的只有「以前改過什麼」的紀錄。"/>
      </StackPanel>
    </Border>
    <Border Background="#F3EBEA" BorderBrush="#D8C2BF" BorderThickness="1"
            CornerRadius="10" Padding="16" Margin="0,12,0,0">
      <TextBlock TextWrapping="Wrap" LineHeight="21" Foreground="#6B3029"
                 Text="仍要知道的事：GitHub 在強制推送後，舊的 commit 有一段時間還能用完整 SHA 直接開啟，要等它自己回收。如果是真正外洩的密碼或金鑰，請直接更換該密碼／金鑰，並考慮寫信請 GitHub Support 立即清除；光靠這個按鈕不夠。另外，別人已經 clone 或 fork 走的副本，你刪不掉。"/>
    </Border>
    <TextBlock Margin="0,16,0,6" TextWrapping="Wrap">
      確定的話，請在下面輸入 <Run FontFamily="Consolas" FontWeight="Bold" Text="DELETE"/> 這五個字母：
    </TextBlock>
    <TextBox x:Name="TxtConfirm" FontFamily="Consolas" FontSize="15" Padding="10,8"
             BorderBrush="#C3C9BF" BorderThickness="1"/>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
      <Button x:Name="BtnCancel" Content="取消" Padding="20,9" Margin="0,0,10,0" IsCancel="True"/>
      <Button x:Name="BtnGo" Content="確認清除" Padding="20,9" IsEnabled="False"
              Background="#8C3A32" Foreground="White" BorderThickness="0" FontWeight="SemiBold"/>
    </StackPanel>
  </StackPanel>
</Window>
'@
    $dw = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$dxaml)))
    $dw.Owner = $win
    $tc = $dw.FindName('TxtConfirm')
    $go = $dw.FindName('BtnGo')
    $ca = $dw.FindName('BtnCancel')
    $tc.Add_TextChanged({ $go.IsEnabled = ($tc.Text.Trim() -ceq 'DELETE') })
    $go.Add_Click({ $dw.DialogResult = $true })
    $ca.Add_Click({ $dw.DialogResult = $false })
    $tc.Focus() | Out-Null
    return ($dw.ShowDialog() -eq $true)
}

$BtnWipe.Add_Click({
    if (-not (Test-Path -LiteralPath (Join-Path $Root '.git'))) {
        Write-Log "[錯誤] 這個資料夾還不是 Git repository。"
        return
    }
    if (-not (Show-WipeConfirm)) { Write-Log "已取消，沒有任何東西被刪除。"; return }

    $BtnWipe.IsEnabled = $false
    $BtnPublish.IsEnabled = $false
    $BtnPick.IsEnabled = $false
    try {
        Write-Log "[1/6] 讀取目前分支…"
        $br = (Invoke-Git @('rev-parse', '--abbrev-ref', 'HEAD')).Output.Trim()
        if ([string]::IsNullOrWhiteSpace($br) -or $br -eq 'HEAD') { $br = 'main' }
        Write-Log "        分支：$br" -Append

        $tmp = 'wipe_' + (Get-Date -Format 'yyyyMMddHHmmss')

        Write-Log "[2/6] 重建目錄頁…" -Append
        $mk = Join-Path $Root 'make-index.ps1'
        if (Test-Path -LiteralPath $mk) {
            try { & powershell -NoProfile -ExecutionPolicy Bypass -File $mk 2>&1 | Out-Null } catch { }
        }

        Write-Log "[3/6] 建立全新的起始 commit…" -Append
        $r1 = Invoke-Git @('checkout', '--orphan', $tmp)
        if ($r1.Code -ne 0) { Write-Log ("[錯誤] " + $r1.Output) -Append; return }
        [void](Invoke-Git @('add', '-A'))
        $r2 = Invoke-Git @('commit', '-m', 'Initial commit')
        if ($r2.Code -ne 0) { Write-Log ("[錯誤] Commit 失敗：`r`n" + $r2.Output) -Append; return }

        Write-Log "[4/6] 刪除舊分支…" -Append
        [void](Invoke-Git @('branch', '-D', $br))
        $r3 = Invoke-Git @('branch', '-m', $br)
        if ($r3.Code -ne 0) { Write-Log ("[錯誤] " + $r3.Output) -Append; return }

        Write-Log "[5/6] 強制推送到 GitHub…" -Append
        $r4 = Invoke-Git @('push', '-f', '-u', 'origin', $br)
        if ($r4.Code -ne 0) {
            Write-Log ("[錯誤] 推送失敗：`r`n" + $r4.Output +
                       "`r`n`r`n本機歷史已經清掉，但 GitHub 上還是舊的。網路恢復後再按一次即可。") -Append
            return
        }

        Write-Log "[6/6] 清理本機殘留物件…" -Append
        [void](Invoke-Git @('reflog', 'expire', '--expire=now', '--all'))
        [void](Invoke-Git @('gc', '--prune=now', '--quiet'))

        $Global:NewFiles.Clear()
        $Global:RemovedFiles.Clear()
        [void](Refresh-FileList)
        Write-Log ("歷史紀錄已清除。現在整個 repository 只剩一個 commit。`r`n" +
                   "網站內容不變，網址如下：")
        Show-Urls
    }
    catch { Write-Log ("[錯誤] " + $_.Exception.Message) -Append }
    finally {
        $BtnWipe.IsEnabled = $true
        $BtnPublish.IsEnabled = $true
        $BtnPick.IsEnabled = $true
    }
})

$BtnCopyAll.Add_Click({
    $lines = @()
    foreach ($u in $LstUrls.ItemsSource) { $lines += ("{0}`r`n{1}" -f $u.Title, $u.Url) }
    if ($lines.Count -gt 0) {
        [System.Windows.Clipboard]::SetText(($lines -join "`r`n`r`n"))
        $BtnCopyAll.Content = "已複製"
        $t = New-Object System.Windows.Threading.DispatcherTimer
        $t.Interval = [TimeSpan]::FromSeconds(1.6)
        $t.Add_Tick({ $BtnCopyAll.Content = "複製全部網址"; $this.Stop() })
        $t.Start()
    }
})

$BtnPublish.Add_Click({
    $LstUrls.ItemsSource = $null
    $BtnCopyAll.IsEnabled = $false
    $BtnPublish.IsEnabled = $false
    $BtnPick.IsEnabled = $false
    $orig = $BtnPublish.Content
    $BtnPublish.Content = "發布中…"

    try {
        # -- checks --
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
            Write-Log "[錯誤] 找不到 Git。請先安裝 Git for Windows：`r`nhttps://git-scm.com/download/win"
            return
        }
        if (-not (Test-Path -LiteralPath (Join-Path $Root '.git'))) {
            Write-Log "[錯誤] 這個資料夾還不是 Git repository。請先執行 setup.bat。"
            return
        }
        $htmlCount = @(Get-ChildItem -LiteralPath $DocsDir -Filter *.html -File |
                       Where-Object { $_.Name -ne 'index.html' }).Count
        if ($htmlCount -eq 0 -and $Global:RemovedFiles.Count -eq 0) {
            Write-Log "docs\ 裡還沒有任何 HTML 頁面。請先選擇檔案。"
            return
        }

        Write-Log "[1/4] 重建目錄頁 index.html…"
        $mk = Join-Path $Root 'make-index.ps1'
        if (Test-Path -LiteralPath $mk) {
            try {
                $r = & powershell -NoProfile -ExecutionPolicy Bypass -File $mk 2>&1 | Out-String
                Write-Log "        完成。" -Append
            } catch {
                Write-Log "        [警告] 目錄頁重建失敗，繼續發布。" -Append
            }
        }

        Write-Log "[2/4] 檢查變更…" -Append
        [void](Invoke-Git @('add', '-A'))
        $st = Invoke-Git @('status', '--porcelain')
        if ([string]::IsNullOrWhiteSpace($st.Output)) {
            Write-Log "`r`n沒有任何變更，網站已經是最新的。" -Append
            Show-Urls
            return
        }
        $changed = ($st.Output -split "`r?`n" | Where-Object { $_ } | ForEach-Object { $_.Trim() })
        Write-Log ("        將發布 " + $changed.Count + " 項變更。") -Append

        Write-Log "[3/4] 建立 commit…" -Append
        $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm'
        $cm = Invoke-Git @('commit', '-m', "Deploy $stamp")
        if ($cm.Code -ne 0) {
            Write-Log ("[錯誤] Commit 失敗：`r`n" + $cm.Output) -Append
            return
        }

        Write-Log "[4/4] 推送到 GitHub…（第一次可能會跳出登入視窗）" -Append
        $ps = Invoke-Git @('push')
        if ($ps.Code -ne 0) {
            Write-Log ("[錯誤] 推送失敗：`r`n" + $ps.Output + "`r`n`r`n多半是網路或登入過期，再試一次通常就好。") -Append
            return
        }

        $done = "發布完成。GitHub Pages 通常在 1 分鐘內更新。"
        if ($Global:RemovedFiles.Count -gt 0) {
            $done += "`r`n已下架：" + ($Global:RemovedFiles -join '、')
        }
        Write-Log ($done + "`r`n下面是目前線上的完整網址：")
        $Global:NewFiles.Clear()
        $Global:RemovedFiles.Clear()
        [void](Refresh-FileList)
        Show-Urls
    }
    catch {
        Write-Log ("[錯誤] " + $_.Exception.Message) -Append
    }
    finally {
        $BtnPublish.Content = $orig
        $BtnPublish.IsEnabled = $true
        $BtnPick.IsEnabled = $true
    }
})

function Show-Urls {
    if (-not $Global:SiteBase) { return }
    $items = New-Object System.Collections.ObjectModel.ObservableCollection[object]
    $items.Add([pscustomobject]@{
        Title = '目錄頁（首頁）'
        Url   = $Global:SiteBase
    })
    $files = Get-ChildItem -LiteralPath $DocsDir -Filter *.html -File |
             Where-Object { $_.Name -ne 'index.html' } |
             Sort-Object LastWriteTime -Descending
    foreach ($f in $files) {
        $items.Add([pscustomobject]@{
            Title = (Get-HtmlTitle -Path $f.FullName)
            Url   = $Global:SiteBase + [uri]::EscapeDataString($f.Name)
        })
    }
    $LstUrls.ItemsSource = $items
    $BtnCopyAll.IsEnabled = ($items.Count -gt 0)
}

[void]$win.ShowDialog()
