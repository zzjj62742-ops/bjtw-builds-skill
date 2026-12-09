<#
.SYNOPSIS
    零 AI 额度拉取王者荣耀官网（pvp.qq.com）全英雄 5v5 热门出装与铭文数据，
    并对照边境突围装备池标记池外装备，生成 references/official-5v5-index.json。
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

$skillRoot = Split-Path -Parent $PSScriptRoot
$outPath = Join-Path $skillRoot "references\official-5v5-index.json"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$gbk = [System.Text.Encoding]::GetEncoding("gbk")

function Get-Utf8Json($url) {
    $wc = New-Object System.Net.WebClient
    $wc.Encoding = [System.Text.Encoding]::UTF8
    $wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
    $raw = $wc.DownloadString($url).TrimStart([char]0xFEFF)
    return ($raw | ConvertFrom-Json)
}

function Clean-HtmlText($text) {
    if ([string]::IsNullOrWhiteSpace($text)) { return "" }
    $t = [regex]::Replace($text, '<[^>]+>', '')
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    $t = [regex]::Replace($t, '\s+', ' ').Trim()
    $t = $t -replace '^Tips[：:]\s*', ''
    return $t
}

Write-Host "Fetching herolist.json, item.json, ming.json from pvp.qq.com..."
$herolist = Get-Utf8Json "https://pvp.qq.com/web201605/js/herolist.json"
$itemlist = Get-Utf8Json "https://pvp.qq.com/web201605/js/item.json"
$minglist = Get-Utf8Json "https://pvp.qq.com/web201605/js/ming.json"

$itemMap = @{}
foreach ($it in $itemlist) {
    $itemMap[[string]$it.item_id] = $it.item_name
}

$mingMap = @{}
foreach ($mg in $minglist) {
    $mingMap[[string]$mg.ming_id] = $mg.ming_name
}

$roleMap = @{
    "1" = "战士"
    "2" = "法师"
    "3" = "坦克"
    "4" = "刺客"
    "5" = "射手"
    "6" = "辅助"
}

# 边境突围可购买装备池（41 件，与 references/equipment-pool.md 保持一致）
$borderPool = New-Object 'System.Collections.Generic.HashSet[string]'
@(
    # 物理 13
    "末世", "无尽战刃", "无尽", "宗师之力", "闪电匕首", "影刃", "暗影战斧", "逐日之弓",
    "逐风", "名刀·司命", "名刀司命", "幽影袖箭", "碎星锤", "破魔刀", "寒霜侵袭",
    # 法术 13
    "圣杯", "虚无法杖", "博学者之怒", "回响之杖", "痛苦面具", "巫术法杖", "时之预言",
    "辉月", "炽热支配者", "日暮之流", "凝冰之息", "金色圣剑", "梦魇之牙",
    # 防御 10
    "红莲斗篷", "不祥征兆", "旭日初光", "不死鸟之眼", "魔女斗篷", "极寒风暴",
    "爆裂之甲", "冰痕之握", "反伤刺甲", "血魔之怒",
    # 鞋子 5
    "影忍之足", "抵抗之靴", "冷静之靴", "秘法之靴", "急速战靴"
) | ForEach-Object { [void]$borderPool.Add($_) }

$heroesOut = New-Object System.Collections.ArrayList
$detailOk = 0

foreach ($h in $herolist) {
    $roles = @()
    if ($h.roles) {
        foreach ($r in ($h.roles -split '\|')) {
            if ($roleMap.ContainsKey($r)) { $roles += $roleMap[$r] }
        }
    } elseif ($h.hero_type -and $roleMap.ContainsKey([string]$h.hero_type)) {
        $roles += $roleMap[[string]$h.hero_type]
    }

    $url = "https://pvp.qq.com/web201605/herodetail/$($h.ename).shtml"
    $status = "ok"
    $mingNames = @()
    $mingTips = ""
    $builds = @()

    try {
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = $gbk
        $wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
        $html = $wc.DownloadString($url)
        $cleanHtml = [regex]::Replace($html, '<!--[\s\S]*?-->', '')

        # 铭文
        $mingMatch = [regex]::Match($cleanHtml, 'data-ming="([^"]+)"')
        if ($mingMatch.Success) {
            foreach ($mid in ($mingMatch.Groups[1].Value -split '\|')) {
                if ($mingMap.ContainsKey($mid)) { $mingNames += $mingMap[$mid] }
                elseif ($mid) { $mingNames += $mid }
            }
        }

        $mingTipMatch = [regex]::Match($cleanHtml, '<p class="sugg-tips">([\s\S]*?)</p>')
        if ($mingTipMatch.Success) {
            $mingTips = Clean-HtmlText $mingTipMatch.Groups[1].Value
        }

        # 出装方案（通常 2 套）
        $equipBlocks = [regex]::Matches($cleanHtml, '<div class="equip-info[\s\S]*?</div>')
        foreach ($blk in $equipBlocks) {
            $bHtml = $blk.Value
            $itemMatch = [regex]::Match($bHtml, 'data-item="([^"]+)"')
            if (-not $itemMatch.Success) { continue }
            $items = @()
            $outOfPool = @()
            foreach ($iid in ($itemMatch.Groups[1].Value -split '\|')) {
                $iname = if ($itemMap.ContainsKey($iid)) { $itemMap[$iid] } else { $iid }
                if (-not $iname) { continue }
                $items += $iname
                if (-not $borderPool.Contains($iname)) {
                    $outOfPool += $iname
                }
            }
            $tipMatch = [regex]::Match($bHtml, '<p class="equip-tips">([\s\S]*?)</p>')
            $bTip = if ($tipMatch.Success) { Clean-HtmlText $tipMatch.Groups[1].Value } else { "" }

            $builds += [PSCustomObject]@{
                items       = $items
                out_of_pool = $outOfPool
                tips        = $bTip
            }
        }

        if ($builds.Count -gt 0 -or $mingNames.Count -gt 0) {
            $detailOk++
        } else {
            $status = "empty_detail"
        }
    } catch {
        $status = "no_detail_page"
    }

    [void]$heroesOut.Add([PSCustomObject]@{
        ename     = $h.ename
        cname     = $h.cname
        title     = $h.title
        roles     = $roles
        status    = $status
        ming      = $mingNames
        ming_tips = $mingTips
        builds    = $builds
    })
}

$result = [PSCustomObject]@{
    generated_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:sszzz")
    source       = "pvp.qq.com"
    total_heroes = $heroesOut.Count
    detail_ok    = $detailOk
    heroes       = $heroesOut
}

$json = $result | ConvertTo-Json -Depth 6 -Compress
[System.IO.File]::WriteAllText($outPath, $json, $utf8NoBom)
Write-Host "Done! total_heroes=$($heroesOut.Count), detail_ok=$detailOk -> $outPath"
