--[[
WiFiReporter - Comprehensive WiFi/802.11 Analysis Plugin
Menu: Tools -> WiFiReporter (or PacketReporter/4-5. WiFi Report if PacketReporter is installed)

Features:
- PHY/RF Health: RSSI, SNR, channel usage, data rates, retry analysis
- MAC/DLC Reliability: Frame types, retransmissions, FCS errors
- Authentication/Association: Success rates, roaming events, deauth analysis
- Client Analysis: Weak clients, airtime talkers, per-client statistics

All reports work with currently loaded/captured packets and applied filters.
Exports to PDF with paper size options (A4 / Legal).

Tested with Wireshark 4.x
--]]

if not gui_enabled() then return end

-- Register plugin info with Wireshark
set_plugin_info({
    version = "0.1.2",
    author = "Walter Hofstetter",
    description = "Generate comprehensive WiFi/802.11 analysis reports with charts and PDF export",
    repository = "https://github.com/netwho/WiFiReporter"
})

------------------------------------------------------------
-- Paper Size Configurations
------------------------------------------------------------
local PAPER_SIZES = {
  A4 = { width = 794, height = 1123, name = "A4" },      -- 210mm x 297mm at 96 DPI
  LEGAL = { width = 816, height = 1344, name = "Legal" }  -- 8.5" x 14" at 96 DPI
}

-- Global setting for paper size (can be changed by user)
local current_paper_size = PAPER_SIZES.A4

------------------------------------------------------------
-- Fields Extraction (WiFi/802.11 Specific)
------------------------------------------------------------
local F = Field.new

-- Radiotap / PHY Layer
local f_rssi = F("radiotap.dbm_antsignal")
local f_noise, f_channel_freq, f_channel_flags
pcall(function() f_noise = F("radiotap.dbm_antnoise") end)
pcall(function() f_channel_freq = F("radiotap.channel.freq") end)
pcall(function() f_channel_flags = F("radiotap.channel.flags") end)

-- Data rates
local f_datarate = F("radiotap.datarate")
local f_mcs_index, f_mcs_bw, f_mcs_gi
pcall(function() f_mcs_index = F("radiotap.mcs.index") end)
pcall(function() f_mcs_bw = F("radiotap.mcs.bw") end)
pcall(function() f_mcs_gi = F("radiotap.mcs.gi") end)

-- VHT (802.11ac)
local f_vht_mcs, f_vht_nss, f_vht_bw
pcall(function() f_vht_mcs = F("radiotap.vht.mcs") end)
pcall(function() f_vht_nss = F("radiotap.vht.nss") end)
pcall(function() f_vht_bw = F("radiotap.vht.bw") end)

-- 802.11 MAC Layer
local f_wlan_fc_type = F("wlan.fc.type")
local f_wlan_fc_subtype = F("wlan.fc.subtype")
local f_wlan_fc_retry = F("wlan.fc.retry")
local f_wlan_bssid = F("wlan.bssid")
local f_wlan_ssid, f_wlan_ssid_alt
pcall(function() f_wlan_ssid = F("wlan_mgt.ssid") end)
pcall(function() f_wlan_ssid_alt = F("wlan.ssid") end)
local f_wlan_sa = F("wlan.sa")
local f_wlan_da = F("wlan.da")
local f_wlan_ta = F("wlan.ta")
local f_wlan_ra = F("wlan.ra")
local f_wlan_seq = F("wlan.seq")
local f_wlan_qos_tid
pcall(function() f_wlan_qos_tid = F("wlan.qos.tid") end)

-- MAC vendor/OUI resolution fields
local f_wlan_sa_resolved, f_wlan_ta_resolved, f_wlan_bssid_resolved
pcall(function() f_wlan_sa_resolved = F("wlan.sa_resolved") end)
pcall(function() f_wlan_ta_resolved = F("wlan.ta_resolved") end)
pcall(function() f_wlan_bssid_resolved = F("wlan.bssid_resolved") end)

-- FCS Status
local f_wlan_fcs_status, f_wlan_fcs_bad
pcall(function() f_wlan_fcs_status = F("wlan.fcs.status") end)
pcall(function() f_wlan_fcs_bad = F("wlan.fcs.bad") end)

-- Association/Authentication
local f_wlan_status_code, f_wlan_reason_code, f_wlan_cap_privacy
pcall(function() f_wlan_status_code = F("wlan_mgt.fixed.status_code") end)
pcall(function() f_wlan_reason_code = F("wlan_mgt.fixed.reason_code") end)
pcall(function() f_wlan_cap_privacy = F("wlan_mgt.fixed.capabilities.privacy") end)

-- EAPOL (WPA handshake)
local f_eapol
pcall(function() f_eapol = F("eapol") end)

-- Frame basics
local f_frame_len = F("frame.len")
local f_frame_time = F("frame.time_epoch")

------------------------------------------------------------
-- Utility Functions (Copied from PacketReporter)
------------------------------------------------------------
local function f2s(field)
  if not field then return nil end
  local ok, v = pcall(function() return tostring(field()) end)
  if ok and v and v ~= "" then return v end
  return nil
end

local function f2n(field)
  if not field then return nil end
  local ok, v = pcall(function() return tonumber(tostring(field())) end)
  if ok and v then return v end
  return nil
end

-- Convert hex string (e.g. "43:6f:68:65:72:65:72") to ASCII
local function hex_to_ascii(hex_str)
  if not hex_str or hex_str == "" then return nil end
  
  -- Check if it's a hex string with colons
  if hex_str:match("^[0-9a-fA-F:]+$") and hex_str:find(":") then
    local result = {}
    for hex_byte in hex_str:gmatch("([0-9a-fA-F]+)") do
      local byte_val = tonumber(hex_byte, 16)
      if byte_val and byte_val >= 32 and byte_val <= 126 then
        table.insert(result, string.char(byte_val))
      else
        -- Non-printable character, return original
        return hex_str
      end
    end
    return table.concat(result)
  end
  
  -- Not a hex string, return as-is
  return hex_str
end

local function xml_escape(s)
  if not s then return "" end
  s = tostring(s)
  s = s:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
       :gsub("\"","&quot;"):gsub("'","&apos;")
  return s
end

local function format_bytes(bytes)
  if bytes < 1024 then return string.format("%d B", bytes)
  elseif bytes < 1024*1024 then return string.format("%.1f KB", bytes/1024)
  elseif bytes < 1024*1024*1024 then return string.format("%.1f MB", bytes/(1024*1024))
  else return string.format("%.1f GB", bytes/(1024*1024*1024)) end
end

local function try_open_in_browser(path)
  if type(browser_open_url) == "function" then
    local ok = pcall(function() browser_open_url("file://"..path) end)
    if ok then return true end
  end
  return false
end

local function tmp_svg()
  return os.tmpname() .. ".svg"
end

local function get_home_dir()
  local home = os.getenv("HOME") or os.getenv("USERPROFILE")
  if home and home ~= "" then return home end
  local tmp = os.tmpname()
  return tmp:match("^(.*)[/\\]") or "."
end

-- Detect OS
local function is_windows()
  return package.config:sub(1,1) == '\\'
end

local IS_WINDOWS = is_windows()

-- Cache for detected converters (avoid re-detection)
local CACHED_CONVERTERS = nil

-- Base64 encoding function
local function encode_base64(data)
  local b = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
  return ((data:gsub('.', function(x) 
    local r,b='',x:byte()
    for i=8,1,-1 do r=r..(b%2^i-b%2^(i-1)>0 and '1' or '0') end
    return r;
  end)..'0000'):gsub('%d%d%d?%d?%d?%d?', function(x)
    if (#x < 6) then return '' end
    local c=0
    for i=1,6 do c=c+(x:sub(i,i)=='1' and 2^(6-i) or 0) end
    return b:sub(c+1,c+1)
  end)..({ '', '==', '=' })[#data%3+1])
end

local function read_config_files()
  local home = get_home_dir()
  local config_dir = home .. "/.wifi_reporter"
  local logo_path = config_dir .. "/Logo.png"
  local desc_path = config_dir .. "/wifi_reporter.txt"
  
  local config = {
    logo_exists = false,
    logo_base64 = nil,
    description = {}
  }
  
  -- Read and encode logo as base64
  local logo_file = io.open(logo_path, "rb")
  if logo_file then
    local logo_data = logo_file:read("*all")
    logo_file:close()
    if logo_data and #logo_data > 0 then
      config.logo_exists = true
      config.logo_base64 = encode_base64(logo_data)
    end
  end
  
  -- Read description file (max 3 lines)
  local desc_file = io.open(desc_path, "r")
  if desc_file then
    local line_count = 0
    for line in desc_file:lines() do
      if line_count < 3 then
        table.insert(config.description, line)
        line_count = line_count + 1
      end
    end
    desc_file:close()
  end
  
  -- Use defaults if no description
  if #config.description == 0 then
    config.description = {
      "WiFi Reporter - Wireless Network Analysis Report",
      "Comprehensive analysis of 802.11 wireless traffic",
      "Generated: " .. os.date("%Y-%m-%d %H:%M:%S")
    }
  end
  
  return config
end

-- Generate cover page with logo, description, and TOC
local function generate_cover_page(paper, config, toc_items)
  local out = {}
  local function add(s) table.insert(out, s) end
  
  add('<?xml version="1.0" encoding="UTF-8"?>\n')
  add('<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n')
  add(string.format('<svg version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d">\n', paper.width, paper.height))
  add('<rect x="0" y="0" width="100%" height="100%" fill="white"/>\n')
  
  -- Logo (if exists) - centered at top
  local y_pos = 100
  if config.logo_exists and config.logo_base64 then
    add(string.format('<image x="%d" y="%d" width="400" height="200" xlink:href="data:image/png;base64,%s" preserveAspectRatio="xMidYMid meet"/>\n',
      (paper.width - 400) / 2, y_pos, config.logo_base64))
    y_pos = y_pos + 250
  else
    add(string.format('<text x="%d" y="%d" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="48" font-weight="700" fill="#2C7BB6">WiFi Reporter</text>\n',
      paper.width / 2, y_pos))
    y_pos = y_pos + 100
  end
  
  -- Description (3 lines)
  for i, line in ipairs(config.description) do
    add(string.format('<text x="100" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="14" fill="#333">%s</text>\n',
      y_pos + (i-1) * 25, xml_escape(line)))
  end
  y_pos = y_pos + 120
  
  -- Horizontal line separator
  add(string.format('<line x1="80" y1="%d" x2="%d" y2="%d" stroke="#2C7BB6" stroke-width="2"/>\n',
    y_pos, paper.width - 80, y_pos))
  y_pos = y_pos + 40
  
  -- Table of Contents title
  add(string.format('<text x="100" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="20" font-weight="700" fill="#2C7BB6">Table of Contents</text>\n',
    y_pos))
  y_pos = y_pos + 80
  
  -- TOC items
  for _, item in ipairs(toc_items) do
    add(string.format('<text x="120" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="12" fill="#333">%s</text>\n',
      y_pos, xml_escape(item.title)))
    add(string.format('<text x="%d" y="%d" text-anchor="end" font-family="Arial, Helvetica, sans-serif" font-size="12" fill="#666">%d</text>\n',
      paper.width - 120, y_pos, item.page))
    y_pos = y_pos + 25
  end
  
  -- Footer
  add(string.format('<text x="%d" y="%d" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="10" fill="#999">Generated by WiFi Reporter on %s</text>\n',
    paper.width / 2, paper.height - 50, os.date("%Y-%m-%d %H:%M:%S")))
  
  add('</svg>\n')
  return table.concat(out)
end

-- Cache for detected converters (avoid re-detection)
local CACHED_CONVERTERS = nil

-- VBScript wrapper for completely silent Windows execution
local function run_vbs_silent(cmd)
  local bat_path = os.tmpname() .. ".bat"
  local f = io.open(bat_path, "w")
  if not f then return false end
  f:write("@echo off\n")
  f:write(cmd .. "\n")
  f:close()
  
  local vbs_path = os.tmpname() .. ".vbs"
  local vbs_content = string.format([[
Set objShell = CreateObject("WScript.Shell")
returnCode = objShell.Run("%s", 0, True)
WScript.Quit returnCode
]], bat_path:gsub("\\", "\\\\"))
  
  f = io.open(vbs_path, "w")
  if not f then
    os.remove(bat_path)
    return false
  end
  f:write(vbs_content)
  f:close()
  
  local rc = os.execute('cscript.exe //Nologo "' .. vbs_path .. '" >NUL 2>&1')
  os.remove(vbs_path)
  os.remove(bat_path)
  
  return rc == true or rc == 0
end

-- Silent command execution
local function run_silent(cmd)
  if IS_WINDOWS then
    return run_vbs_silent(cmd)
  else
    local rc = os.execute(cmd)
    return rc == true or rc == 0
  end
end

local function run_sh(cmd)
  if IS_WINDOWS then
    local rc = os.execute(cmd .. " >NUL 2>NUL")
    return rc == true or rc == 0
  else
    local rc = os.execute(cmd)
    return rc == true or rc == 0
  end
end

local function popen_silent(cmd, mode)
  if IS_WINDOWS then
    return io.popen(cmd .. " 2>NUL", mode)
  else
    return io.popen(cmd, mode)
  end
end

local function find_cmd(candidates)
  for _,c in ipairs(candidates) do
    if c:find("/") or c:find("\\") then
      local paths_to_check = {c}
      if IS_WINDOWS and not c:match("%.exe$") then
        table.insert(paths_to_check, c .. ".exe")
      end
      
      for _, path in ipairs(paths_to_check) do
        local f = io.open(path, "r")
        if f then
          f:close()
          return path
        end
      end
    else
      if IS_WINDOWS then
        local handle = popen_silent("where " .. c, "r")
        if handle then
          local result = handle:read("*l")
          handle:close()
          if result and result ~= "" and not result:match("Could not find") and not result:match("INFO:") then
            return c
          end
        end
      else
        if run_sh("sh -c 'command -v "..c.." >/dev/null 2>&1'") then
          return c
        end
      end
    end
  end
  return nil
end

local function detect_converters()
  if CACHED_CONVERTERS then
    return CACHED_CONVERTERS
  end
  
  local programfiles = os.getenv("ProgramFiles") or "C:\\Program Files"
  local programfiles_x86 = os.getenv("ProgramFiles(x86)") or "C:\\Program Files (x86)"
  
  local rsvg_candidates = {
    "rsvg-convert",
    "/opt/homebrew/bin/rsvg-convert", "/usr/local/bin/rsvg-convert", "/usr/bin/rsvg-convert",
    programfiles .. "\\rsvg-convert\\rsvg-convert.exe",
    "C:\\ProgramData\\chocolatey\\bin\\rsvg-convert.exe"
  }
  local inkscape_candidates = {
    "inkscape",
    "/Applications/Inkscape.app/Contents/MacOS/inkscape",
    "/opt/homebrew/bin/inkscape", "/usr/local/bin/inkscape", "/usr/bin/inkscape",
    programfiles .. "\\Inkscape\\bin\\inkscape.exe",
    programfiles_x86 .. "\\Inkscape\\bin\\inkscape.exe"
  }
  local pdfunite_candidates = {
    "pdfunite",
    "/opt/homebrew/bin/pdfunite", "/usr/local/bin/pdfunite", "/usr/bin/pdfunite",
    programfiles .. "\\poppler\\Library\\bin\\pdfunite.exe",
    "C:\\ProgramData\\chocolatey\\bin\\pdfunite.exe"
  }
  
  CACHED_CONVERTERS = {
    rsvg = find_cmd(rsvg_candidates),
    inkscape = find_cmd(inkscape_candidates),
    pdfunite = find_cmd(pdfunite_candidates)
  }
  
  return CACHED_CONVERTERS
end

local function get_reports_directory()
  local home = get_home_dir()
  local sep = IS_WINDOWS and "\\" or "/"
  local docs_dir = home .. sep .. "Documents"
  local reports_dir = docs_dir .. sep .. "WiFiReporter Reports"
  
  if IS_WINDOWS then
    run_silent('if (!(Test-Path "' .. reports_dir:gsub("\\", "/") .. '")) { New-Item -ItemType Directory -Path "' .. reports_dir:gsub("\\", "/") .. '" -Force | Out-Null }')
  else
    os.execute('mkdir -p "' .. reports_dir .. '" 2>/dev/null')
  end
  
  local test_file = reports_dir .. sep .. ".test"
  local f = io.open(test_file, "w")
  if f then
    f:close()
    os.remove(test_file)
    return reports_dir
  end
  
  return home
end

local function open_pdf_with_default_app(pdf_path)
  if IS_WINDOWS then
    local ps_path = pdf_path:gsub("\\", "\\\\")
    local ps_cmd = string.format('powershell.exe -WindowStyle Hidden -Command "Start-Process -FilePath \'%s\'"', ps_path)
    local rc = os.execute(ps_cmd)
    return rc == true or rc == 0
  else
    local cmd = 'open "' .. pdf_path .. '"'
    if not run_sh(cmd) then
      cmd = 'xdg-open "' .. pdf_path .. '"'
      return run_sh(cmd)
    end
    return true
  end
end

-- Simple PDF export
local function export_pdf(svg_path, tw, tools)
  local reports_dir = get_reports_directory()
  local stamp = os.date("%Y%m%d-%H%M%S")
  local sep = IS_WINDOWS and "\\" or "/"
  local pdf_path = reports_dir .. sep .. "WiFiReport-" .. stamp .. ".pdf"
  
  tw:append("Exporting PDF...\n")
  
  if tools.rsvg then
    local cmd = string.format('%s -f pdf -o "%s" "%s" 2>&1', tools.rsvg, pdf_path, svg_path)
    local handle = IS_WINDOWS and popen_silent(cmd, "r") or io.popen(cmd)
    local result = handle:read("*a")
    local success = handle:close()
    
    if success then
      tw:append("✓ PDF exported: " .. pdf_path .. "\n")
      if open_pdf_with_default_app(pdf_path) then
        tw:append("✓ PDF opened successfully\n")
      end
      return pdf_path
    else
      tw:append("✗ rsvg-convert failed\n")
    end
  end
  
  if tools.inkscape then
    local cmd
    if IS_WINDOWS then
      cmd = '"' .. tools.inkscape .. '" "' .. svg_path .. '" --export-type=pdf --export-filename="' .. pdf_path .. '"'
    else
      cmd = "sh -c '\"" .. tools.inkscape .. "\" \"" .. svg_path .. "\" --export-type=pdf --export-filename=\"" .. pdf_path .. "\"'"
    end
    if run_sh(cmd) then
      tw:append("✓ PDF exported: " .. pdf_path .. "\n")
      if open_pdf_with_default_app(pdf_path) then
        tw:append("✓ PDF opened successfully\n")
      end
      return pdf_path
    end
  end
  
  tw:append("✗ PDF export failed - no converter available\n")
  tw:append("Install rsvg-convert: brew install librsvg (macOS)\n")
  tw:append("                   or: sudo apt install librsvg2-bin (Linux)\n")
  return nil
end

-- Helper function to check if we need a page break
local function check_page_break(y_pos, required_space, paper, add_func)
  local bottom_margin = 80  -- Increased margin to be safer
  local top_margin = 80     -- Top margin for new pages
  local page_usable_height = paper.height - bottom_margin - top_margin
  
  -- Calculate which page we're on and position within that page
  local current_page_num = math.floor(y_pos / paper.height)
  local y_in_page = y_pos - (current_page_num * paper.height)
  local space_remaining = paper.height - bottom_margin - y_in_page
  
  -- If not enough space, add padding to move to next page
  if space_remaining < required_space then
    local padding_to_next_page = paper.height - y_in_page
    add_func(string.format('<!-- Page break: space remaining=%d, required=%d, moving to next page -->\n', 
      space_remaining, required_space))
    return y_pos + padding_to_next_page + top_margin  -- Start of next page with top margin
  end
  
  return y_pos  -- Sufficient space on current page
end

-- Multi-page PDF export with cover page
local function export_multipage_pdf(cover_svg, content_svg, total_height, tw, tools, paper)
  local reports_dir = get_reports_directory()
  local stamp = os.date("%Y%m%d-%H%M%S")
  local sep = IS_WINDOWS and "\\" or "/"
  local pdf_path = reports_dir .. sep .. "WiFiReport-" .. stamp .. ".pdf"
  
  tw:append("Exporting multi-page PDF...\n")
  
  local num_pages = math.ceil(total_height / paper.height)
  tw:append(string.format("Creating %d content pages + cover page (%s)\n", num_pages, paper.name))
  
  -- Save cover page
  local cover_svg_path = os.tmpname() .. "_cover.svg"
  local fh = io.open(cover_svg_path, "wb")
  if not fh then
    tw:append("✗ Failed to create cover page\n")
    return nil
  end
  fh:write(cover_svg)
  fh:close()
  
  -- Create content pages
  local page_svgs = {cover_svg_path}
  
  for page_num = 1, num_pages do
    local page_y_start = (page_num - 1) * paper.height
    
    local page_svg = string.format(
      '<?xml version="1.0" encoding="UTF-8"?>\n' ..
      '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n' ..
      '<svg version="1.1" xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">\n' ..
      '<rect x="0" y="0" width="100%%" height="100%%" fill="white"/>\n' ..
      '<g transform="translate(0, %d)">\n',
      paper.width, paper.height, -page_y_start)
    
    page_svg = page_svg .. content_svg .. '</g>\n</svg>\n'
    
    local page_svg_path = os.tmpname() .. "_page" .. page_num .. ".svg"
    fh = io.open(page_svg_path, "wb")
    if fh then
      fh:write(page_svg)
      fh:close()
      table.insert(page_svgs, page_svg_path)
      tw:append(string.format("  Created page %d/%d\n", page_num + 1, num_pages + 1))
    else
      tw:append(string.format("✗ Failed to create page %d\n", page_num))
    end
  end
  
  -- Convert each SVG to PDF
  local page_pdfs = {}
  
  if tools.rsvg then
    tw:append("Converting pages to PDF...\n")
    for i, svg_path in ipairs(page_svgs) do
      local page_pdf_path = os.tmpname() .. "_page" .. i .. ".pdf"
      local cmd = string.format('%s -f pdf -o "%s" "%s" 2>&1', tools.rsvg, page_pdf_path, svg_path)
      local handle = IS_WINDOWS and popen_silent(cmd, "r") or io.popen(cmd)
      handle:read("*a")
      handle:close()
      
      local pdf_test = io.open(page_pdf_path, "r")
      if pdf_test then
        pdf_test:close()
        table.insert(page_pdfs, page_pdf_path)
      end
    end
  elseif tools.inkscape then
    tw:append("Converting pages to PDF with Inkscape...\n")
    for i, svg_path in ipairs(page_svgs) do
      local page_pdf_path = os.tmpname() .. "_page" .. i .. ".pdf"
      local cmd
      if IS_WINDOWS then
        cmd = '"' .. tools.inkscape .. '" "' .. svg_path .. '" --export-type=pdf --export-filename="' .. page_pdf_path .. '"'
      else
        cmd = "sh -c '\"" .. tools.inkscape .. "\" \"" .. svg_path .. "\" --export-type=pdf --export-filename=\"" .. page_pdf_path .. "\"'"
      end
      if run_sh(cmd) then
        table.insert(page_pdfs, page_pdf_path)
      end
    end
  end
  
  -- Combine PDFs
  if #page_pdfs > 1 then
    if tools.pdfunite then
      tw:append("Combining PDFs...\n")
      local cmd = tools.pdfunite
      for _, pdf in ipairs(page_pdfs) do
        cmd = cmd .. ' "' .. pdf .. '"'
      end
      cmd = cmd .. ' "' .. pdf_path .. '"'
      
      if run_sh(cmd) then
        tw:append("✓ PDF exported: " .. pdf_path .. "\n")
        if open_pdf_with_default_app(pdf_path) then
          tw:append("✓ PDF opened successfully\n")
        end
        
        -- Cleanup
        for _, pdf in ipairs(page_pdfs) do os.remove(pdf) end
        for _, svg in ipairs(page_svgs) do os.remove(svg) end
        return pdf_path
      else
        tw:append("✗ pdfunite failed\n")
      end
    else
      tw:append("⚠ Cannot combine pages - pdfunite not found\n")
      tw:append("  First page saved as: " .. page_pdfs[1] .. "\n")
    end
  elseif #page_pdfs == 1 then
    -- Single page, just rename
    os.rename(page_pdfs[1], pdf_path)
    tw:append("✓ PDF exported: " .. pdf_path .. "\n")
    if open_pdf_with_default_app(pdf_path) then
      tw:append("✓ PDF opened successfully\n")
    end
  end
  
  -- Cleanup
  for _, svg in ipairs(page_svgs) do os.remove(svg) end
  
  return pdf_path
end

local IS_WINDOWS = is_windows()

-- Channel frequency to channel number mapping
local function freq_to_channel(freq)
  if not freq then return "Unknown" end
  -- 2.4 GHz band
  if freq >= 2412 and freq <= 2484 then
    if freq == 2484 then return "14"
    else return tostring((freq - 2412) / 5 + 1) end
  -- 5 GHz band (simplified)
  elseif freq >= 5160 and freq <= 5885 then
    return tostring((freq - 5000) / 5)
  -- 6 GHz band (802.11ax)
  elseif freq >= 5955 and freq <= 7115 then
    return tostring((freq - 5950) / 5)
  end
  return tostring(freq)
end

-- Format RSSI with color coding
local function format_rssi(rssi)
  if rssi >= -50 then return "Excellent"
  elseif rssi >= -60 then return "Good"
  elseif rssi >= -70 then return "Fair"
  else return "Weak" end
end

-- Get MAC vendor/OUI from collected stats
local function get_mac_vendor(mac_addr, stats)
  if not mac_addr or mac_addr == "" or not stats or not stats.mac_vendors then
    return nil
  end
  
  return stats.mac_vendors[mac_addr]
end

-- Dictionary to sorted array helper
local function dict_to_sorted_array(dict, limit)
  local arr = {}
  for k, v in pairs(dict) do
    table.insert(arr, {label = tostring(k), value = v})
  end
  table.sort(arr, function(a,b) return a.value > b.value end)
  if limit and #arr > limit then
    local sum_other = 0
    for i = limit+1, #arr do sum_other = sum_other + arr[i].value end
    local result = {}
    for i = 1, limit do table.insert(result, arr[i]) end
    if sum_other > 0 then
      table.insert(result, {label = "Other", value = sum_other})
    end
    return result
  end
  return arr
end

-- Map 802.11 frame type/subtype to readable names
local function get_frame_type_name(type_num, subtype_num)
  -- Management frames (type 0)
  if type_num == 0 then
    local mgmt_subtypes = {
      [0] = "Association Request",
      [1] = "Association Response",
      [2] = "Reassociation Request",
      [3] = "Reassociation Response",
      [4] = "Probe Request",
      [5] = "Probe Response",
      [8] = "Beacon",
      [9] = "ATIM",
      [10] = "Disassociation",
      [11] = "Authentication",
      [12] = "Deauthentication",
      [13] = "Action"
    }
    return mgmt_subtypes[subtype_num] or string.format("Management (subtype %d)", subtype_num)
  -- Control frames (type 1)
  elseif type_num == 1 then
    local ctrl_subtypes = {
      [8] = "Block Ack Request",
      [9] = "Block Ack",
      [10] = "PS-Poll",
      [11] = "RTS",
      [12] = "CTS",
      [13] = "ACK",
      [14] = "CF-End",
      [15] = "CF-End+CF-Ack"
    }
    return ctrl_subtypes[subtype_num] or string.format("Control (subtype %d)", subtype_num)
  -- Data frames (type 2)
  elseif type_num == 2 then
    local data_subtypes = {
      [0] = "Data",
      [1] = "Data+CF-Ack",
      [2] = "Data+CF-Poll",
      [3] = "Data+CF-Ack+CF-Poll",
      [4] = "Null (no data)",
      [5] = "CF-Ack (no data)",
      [6] = "CF-Poll (no data)",
      [7] = "CF-Ack+CF-Poll (no data)",
      [8] = "QoS Data",
      [9] = "QoS Data+CF-Ack",
      [10] = "QoS Data+CF-Poll",
      [11] = "QoS Data+CF-Ack+CF-Poll",
      [12] = "QoS Null (no data)",
      [14] = "QoS CF-Poll (no data)",
      [15] = "QoS CF-Ack+CF-Poll (no data)"
    }
    return data_subtypes[subtype_num] or string.format("Data (subtype %d)", subtype_num)
  end
  return string.format("Type %d Subtype %d", type_num, subtype_num)
end

------------------------------------------------------------
-- SVG Chart Generation (Simplified from PacketReporter)
------------------------------------------------------------
local function generate_bar_chart(data, title, x, y, width, height, show_values, use_vertical_labels)
  if #data == 0 then return "" end
  
  local out = {}
  local add = function(s) table.insert(out, s) end
  
  -- Calculate max value
  local max_val = 0
  for _, item in ipairs(data) do
    if item.value > max_val then max_val = item.value end
  end
  if max_val == 0 then max_val = 1 end
  
  -- Chart area - adjust for vertical labels if needed
  local bottom_margin = use_vertical_labels and 100 or 40
  local chart_height = height - bottom_margin
  local bar_width = (width - 40) / #data
  
  -- Color palette (matching PacketReporter)
  local colors = {"#2C7BB6", "#00A6CA", "#00CCBC", "#90EE90", "#FFD700", 
                  "#FF8C42", "#FF6B6B", "#D946EF", "#8B5CF6", "#06B6D4"}
  
  -- Bars
  for i, item in ipairs(data) do
    local bar_h = (item.value / max_val) * chart_height
    local bar_x = x + 20 + (i-1) * bar_width
    local bar_y = y + chart_height - bar_h
    local color = colors[((i - 1) % #colors) + 1]
    
    add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="0.8"/>\n',
      bar_x, bar_y, bar_width * 0.8, bar_h, color))
    
    -- Label - either rotated or vertical
    if use_vertical_labels then
      -- Vertical label for long text like MAC addresses
      -- Position at bottom of chart area, text extends downward with rotation
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="8" fill="#555" text-anchor="end" transform="rotate(-90 %.1f %.1f)">%s</text>\n',
        bar_x + bar_width * 0.4, y + chart_height + 10, bar_x + bar_width * 0.4, y + chart_height + 10, xml_escape(item.label)))
    else
      -- Diagonal label for shorter text
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="9" fill="#555" text-anchor="middle" transform="rotate(-45 %.1f %.1f)">%s</text>\n',
        bar_x + bar_width * 0.4, y + chart_height + 15, bar_x + bar_width * 0.4, y + chart_height + 15, xml_escape(item.label)))
    end
    
    -- Value
    if show_values then
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="9" fill="#333" text-anchor="middle">%d</text>\n',
        bar_x + bar_width * 0.4, bar_y - 5, item.value))
    end
  end
  
  return table.concat(out)
end

-- RSSI-specific bar chart with quality-based colors
local function generate_rssi_bar_chart(data, title, x, y, width, height, show_values)
  if #data == 0 then return "" end
  
  local out = {}
  local add = function(s) table.insert(out, s) end
  
  -- Calculate max value
  local max_val = 0
  for _, item in ipairs(data) do
    if item.value > max_val then max_val = item.value end
  end
  if max_val == 0 then max_val = 1 end
  
  -- Chart area
  local chart_height = height - 40
  local bar_width = (width - 40) / #data
  
  -- Function to get color based on RSSI value
  local function get_rssi_color(rssi_label)
    local rssi = tonumber(rssi_label)
    if not rssi then return "#999999" end
    
    if rssi >= -50 then return "#4CAF50"  -- Excellent (green)
    elseif rssi >= -60 then return "#8BC34A"  -- Good (light green)
    elseif rssi >= -70 then return "#FFC107"  -- Fair (yellow/amber)
    else return "#F44336" end  -- Weak (red)
  end
  
  -- Bars
  for i, item in ipairs(data) do
    local bar_h = (item.value / max_val) * chart_height
    local bar_x = x + 20 + (i-1) * bar_width
    local bar_y = y + chart_height - bar_h
    local color = get_rssi_color(item.label)
    
    add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="0.8"/>\n',
      bar_x, bar_y, bar_width * 0.8, bar_h, color))
    
    -- Label with dBm value only
    local label_text = string.format("%s dBm", item.label)
    add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="8" fill="#555" text-anchor="middle" transform="rotate(-45 %.1f %.1f)">%s</text>\n',
      bar_x + bar_width * 0.4, y + chart_height + 15, bar_x + bar_width * 0.4, y + chart_height + 15, xml_escape(label_text)))
    
    -- Value above bar (optional, can be removed if redundant)
    if show_values then
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="9" fill="#333" text-anchor="middle">%d</text>\n',
        bar_x + bar_width * 0.4, bar_y - 5, item.value))
    end
  end
  
  return table.concat(out)
end

-- SNR-specific bar chart with quality-based colors
local function generate_snr_bar_chart(data, title, x, y, width, height, show_values)
  if #data == 0 then return "" end
  
  local out = {}
  local add = function(s) table.insert(out, s) end
  
  -- Calculate max value
  local max_val = 0
  for _, item in ipairs(data) do
    if item.value > max_val then max_val = item.value end
  end
  if max_val == 0 then max_val = 1 end
  
  -- Chart area
  local chart_height = height - 40
  local bar_width = (width - 40) / #data
  
  -- Function to get color based on SNR value
  local function get_snr_color(snr_label)
    local snr = tonumber(snr_label)
    if not snr then return "#999999" end
    
    if snr >= 40 then return "#4CAF50"  -- Excellent (green)
    elseif snr >= 25 then return "#8BC34A"  -- Good (light green)
    elseif snr >= 15 then return "#FFC107"  -- Fair (yellow/amber)
    else return "#F44336" end  -- Poor (red)
  end
  
  -- Bars
  for i, item in ipairs(data) do
    local bar_h = (item.value / max_val) * chart_height
    local bar_x = x + 20 + (i-1) * bar_width
    local bar_y = y + chart_height - bar_h
    local color = get_snr_color(item.label)
    
    add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="0.8"/>\n',
      bar_x, bar_y, bar_width * 0.8, bar_h, color))
    
    -- Label
    add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="9" fill="#555" text-anchor="middle" transform="rotate(-45 %.1f %.1f)">%s</text>\n',
      bar_x + bar_width * 0.4, y + chart_height + 15, bar_x + bar_width * 0.4, y + chart_height + 15, xml_escape(item.label)))
    
    -- Value
    if show_values then
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="9" fill="#333" text-anchor="middle">%d</text>\n',
        bar_x + bar_width * 0.4, bar_y - 5, item.value))
    end
  end
  
  return table.concat(out)
end

local function generate_pie_chart(data, title, cx, cy, radius, show_legend)
  if #data == 0 then return "" end
  
  local out = {}
  local add = function(s) table.insert(out, s) end
  
  -- Calculate total
  local total = 0
  for _, item in ipairs(data) do total = total + item.value end
  if total == 0 then total = 1 end
  
  -- Colors (matching PacketReporter)
  local colors = {"#2C7BB6", "#00A6CA", "#00CCBC", "#90EE90", "#FFD700", 
                  "#FF8C42", "#FF6B6B", "#D946EF", "#8B5CF6", "#06B6D4"}
  
  -- Draw slices
  local current_angle = -90 -- Start at top
  for i, item in ipairs(data) do
    local slice_angle = (item.value / total) * 360
    local end_angle = current_angle + slice_angle
    
    -- Special case: if there's only one item (100%), draw a full circle
    if #data == 1 then
      add(string.format('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" opacity="0.8"/>\n',
        cx, cy, radius, colors[1]))
    else
      -- Convert to radians
      local start_rad = math.rad(current_angle)
      local end_rad = math.rad(end_angle)
      
      local x1 = cx + radius * math.cos(start_rad)
      local y1 = cy + radius * math.sin(start_rad)
      local x2 = cx + radius * math.cos(end_rad)
      local y2 = cy + radius * math.sin(end_rad)
      
      local large_arc = slice_angle > 180 and 1 or 0
      
      add(string.format('<path d="M %.1f %.1f L %.1f %.1f A %.1f %.1f 0 %d 1 %.1f %.1f Z" fill="%s" opacity="0.8"/>\n',
        cx, cy, x1, y1, radius, radius, large_arc, x2, y2, colors[(i-1) % #colors + 1]))
    end
    
    current_angle = end_angle
  end
  
  -- Legend (positioned to the RIGHT of the pie chart)
  if show_legend then
    local legend_x = cx + radius + 30  -- Position to the right
    local legend_y = cy - radius
    for i, item in ipairs(data) do
      local pct = (item.value / total) * 100
      add(string.format('<rect x="%.1f" y="%.1f" width="12" height="12" fill="%s"/>\n',
        legend_x, legend_y + (i-1)*18, colors[(i-1) % #colors + 1]))
      -- Show label with percentage and frame count
      add(string.format('<text x="%.1f" y="%.1f" font-family="Arial" font-size="10" fill="#333">%s (%.1f%%, %d frames)</text>\n',
        legend_x + 18, legend_y + (i-1)*18 + 10, xml_escape(item.label), pct, item.value))
    end
  end
  
  return table.concat(out)
end

------------------------------------------------------------
-- WiFi Statistics Collection
------------------------------------------------------------
local function collect_wifi_statistics()
  local stats = {
    -- PHY/RF Statistics
    phy = {
      rssi_samples = {},
      snr_samples = {},
      channels = {},
      datarates = {},
      mcs_usage = {},
      vht_mcs_usage = {},
      phy_modes = {legacy=0, ht=0, vht=0, he=0},
      total_frames = 0
    },
    
    -- MAC/DLC Statistics
    mac = {
      frame_types = {mgmt=0, control=0, data=0},
      frame_subtypes = {},
      retry_count = 0,
      total_data_frames = 0,
      fcs_good = 0,
      fcs_bad = 0,
      qos_tids = {}
    },
    
    -- Association/Authentication Statistics
    assoc = {
      assoc_req = 0,
      assoc_resp = 0,
      reassoc_req = 0,
      reassoc_resp = 0,
      deauth = 0,
      disassoc = 0,
      status_codes = {},
      reason_codes = {},
      eapol_frames = 0
    },
    
    -- Per-BSSID Statistics
    bssids = {},
    
    -- Per-Client Statistics
    clients = {},
    
    -- MAC vendor mapping
    mac_vendors = {},
    
    -- Airtime estimation
    airtime = {
      by_client = {},  -- Estimated airtime per client
      by_bssid = {},   -- Estimated airtime per BSSID
      total_estimated = 0
    },
    
    -- Time range
    first_time = nil,
    last_time = nil,
    
    -- Totals
    total_bytes = 0,
    total_packets = 0
  }
  
  -- Tap to process packets
  local tap = Listener.new("frame")
  
  function tap.packet(pinfo, tvb)
    stats.total_packets = stats.total_packets + 1
    
    -- Time range
    local ftime = f2n(f_frame_time)
    if ftime then
      if not stats.first_time or ftime < stats.first_time then
        stats.first_time = ftime
      end
      if not stats.last_time or ftime > stats.last_time then
        stats.last_time = ftime
      end
    end
    
    -- Frame length
    local flen = f2n(f_frame_len)
    if flen then stats.total_bytes = stats.total_bytes + flen end
    
    -- Get client MAC early for airtime tracking
    local client_mac = f2s(f_wlan_sa) or f2s(f_wlan_ta)
    local bssid = f2s(f_wlan_bssid)
    
    -- Collect MAC vendor information
    if client_mac and not stats.mac_vendors[client_mac] then
      local vendor = f2s(f_wlan_sa_resolved) or f2s(f_wlan_ta_resolved)
      if vendor and vendor ~= "" and vendor ~= client_mac then
        -- Extract just the manufacturer name (before any underscores or extra info)
        local manuf = vendor:match("^([^_]+)")
        stats.mac_vendors[client_mac] = manuf or vendor
      end
    end
    
    if bssid and not stats.mac_vendors[bssid] then
      local vendor = f2s(f_wlan_bssid_resolved)
      if vendor and vendor ~= "" and vendor ~= bssid then
        local manuf = vendor:match("^([^_]+)")
        stats.mac_vendors[bssid] = manuf or vendor
      end
    end
    
    -- PHY Layer: RSSI and SNR
    local rssi = f2n(f_rssi)
    local noise = f2n(f_noise)
    if rssi then
      local rssi_bucket = math.floor(rssi / 5) * 5 -- 5 dBm buckets
      stats.phy.rssi_samples[rssi_bucket] = (stats.phy.rssi_samples[rssi_bucket] or 0) + 1
      
      if noise then
        local snr = rssi - noise
        local snr_bucket = math.floor(snr / 5) * 5
        stats.phy.snr_samples[snr_bucket] = (stats.phy.snr_samples[snr_bucket] or 0) + 1
      end
    end
    
    -- Channel usage
    local chan_freq = f2n(f_channel_freq)
    if chan_freq then
      local chan = freq_to_channel(chan_freq)
      stats.phy.channels[chan] = (stats.phy.channels[chan] or 0) + 1
    end
    
    -- Data rates
    local datarate = f2n(f_datarate)
    if datarate then
      stats.phy.datarates[datarate] = (stats.phy.datarates[datarate] or 0) + 1
      stats.phy.phy_modes.legacy = stats.phy.phy_modes.legacy + 1
      
      -- Airtime estimation: airtime ≈ frame_length / phy_rate
      -- datarate is in Mbps (0.5 steps), frame length is in bytes
      -- airtime in microseconds = (bytes * 8) / (Mbps)
      if flen and datarate > 0 then
        local airtime_us = (flen * 8) / datarate
        stats.airtime.total_estimated = stats.airtime.total_estimated + airtime_us
        
        -- Track by client
        if client_mac and client_mac ~= "ff:ff:ff:ff:ff:ff" then
          stats.airtime.by_client[client_mac] = (stats.airtime.by_client[client_mac] or 0) + airtime_us
        end
        
        -- Track by BSSID
        if bssid then
          stats.airtime.by_bssid[bssid] = (stats.airtime.by_bssid[bssid] or 0) + airtime_us
        end
      end
    end
    
    -- HT (802.11n) MCS
    local mcs = f2n(f_mcs_index)
    if mcs then
      stats.phy.mcs_usage[mcs] = (stats.phy.mcs_usage[mcs] or 0) + 1
      stats.phy.phy_modes.ht = stats.phy.phy_modes.ht + 1
    end
    
    -- VHT (802.11ac) MCS
    local vht_mcs = f2n(f_vht_mcs)
    if vht_mcs then
      stats.phy.vht_mcs_usage[vht_mcs] = (stats.phy.vht_mcs_usage[vht_mcs] or 0) + 1
      stats.phy.phy_modes.vht = stats.phy.phy_modes.vht + 1
    end
    
    stats.phy.total_frames = stats.phy.total_frames + 1
    
    -- MAC Layer: Frame types
    local fc_type = f2n(f_wlan_fc_type)
    local fc_subtype = f2n(f_wlan_fc_subtype)
    
    if fc_type == 0 then
      stats.mac.frame_types.mgmt = stats.mac.frame_types.mgmt + 1
      
      -- Association/Authentication tracking
      if fc_subtype == 0 then stats.assoc.assoc_req = stats.assoc.assoc_req + 1
      elseif fc_subtype == 1 then stats.assoc.assoc_resp = stats.assoc.assoc_resp + 1
      elseif fc_subtype == 2 then stats.assoc.reassoc_req = stats.assoc.reassoc_req + 1
      elseif fc_subtype == 3 then stats.assoc.reassoc_resp = stats.assoc.reassoc_resp + 1
      elseif fc_subtype == 10 then
        stats.assoc.disassoc = stats.assoc.disassoc + 1
        local reason = f2n(f_wlan_reason_code)
        if reason then
          stats.assoc.reason_codes[reason] = (stats.assoc.reason_codes[reason] or 0) + 1
        end
      elseif fc_subtype == 12 then
        stats.assoc.deauth = stats.assoc.deauth + 1
        local reason = f2n(f_wlan_reason_code)
        if reason then
          stats.assoc.reason_codes[reason] = (stats.assoc.reason_codes[reason] or 0) + 1
        end
      end
      
      -- Status codes from responses
      if fc_subtype == 1 or fc_subtype == 3 then
        local status = f2n(f_wlan_status_code)
        if status then
          stats.assoc.status_codes[status] = (stats.assoc.status_codes[status] or 0) + 1
        end
      end
      
    elseif fc_type == 1 then
      stats.mac.frame_types.control = stats.mac.frame_types.control + 1
    elseif fc_type == 2 then
      stats.mac.frame_types.data = stats.mac.frame_types.data + 1
      stats.mac.total_data_frames = stats.mac.total_data_frames + 1
    end
    
    -- Frame subtypes
    if fc_type and fc_subtype then
      local key = string.format("%d-%d", fc_type, fc_subtype)
      stats.mac.frame_subtypes[key] = (stats.mac.frame_subtypes[key] or 0) + 1
    end
    
    -- Retry tracking
    local retry = f2n(f_wlan_fc_retry)
    if retry == 1 then
      stats.mac.retry_count = stats.mac.retry_count + 1
    end
    
    -- FCS status
    local fcs_status = f2n(f_wlan_fcs_status)
    if fcs_status == 0 then
      stats.mac.fcs_good = stats.mac.fcs_good + 1
    elseif fcs_status == 1 then
      stats.mac.fcs_bad = stats.mac.fcs_bad + 1
    elseif f2s(f_wlan_fcs_bad) then
      stats.mac.fcs_bad = stats.mac.fcs_bad + 1
    end
    
    -- QoS TID
    local tid = f2n(f_wlan_qos_tid)
    if tid then
      stats.mac.qos_tids[tid] = (stats.mac.qos_tids[tid] or 0) + 1
    end
    
    -- EAPOL (WPA handshake)
    if f2s(f_eapol) then
      stats.assoc.eapol_frames = stats.assoc.eapol_frames + 1
    end
    
    -- Per-BSSID tracking
    if bssid then
      if not stats.bssids[bssid] then
        stats.bssids[bssid] = {
          frames = 0,
          bytes = 0,
          ssid = nil,
          clients = {}
        }
      end
      stats.bssids[bssid].frames = stats.bssids[bssid].frames + 1
      if flen then stats.bssids[bssid].bytes = stats.bssids[bssid].bytes + flen end
      
      -- Track SSID (try multiple field names)
      local ssid_raw = f2s(f_wlan_ssid) or f2s(f_wlan_ssid_alt)
      if ssid_raw and ssid_raw ~= "" then
        -- Convert from hex to ASCII if needed
        local ssid = hex_to_ascii(ssid_raw)
        if ssid then
          stats.bssids[bssid].ssid = ssid
        end
      end
    end
    
    -- Per-Client tracking
    if client_mac and client_mac ~= "ff:ff:ff:ff:ff:ff" then
      if not stats.clients[client_mac] then
        stats.clients[client_mac] = {
          frames = 0,
          bytes = 0,
          rssi_total = 0,
          rssi_count = 0,
          rssi_min = nil,
          rssi_max = nil,
          retries = 0
        }
      end
      
      stats.clients[client_mac].frames = stats.clients[client_mac].frames + 1
      if flen then stats.clients[client_mac].bytes = stats.clients[client_mac].bytes + flen end
      
      if rssi then
        stats.clients[client_mac].rssi_total = stats.clients[client_mac].rssi_total + rssi
        stats.clients[client_mac].rssi_count = stats.clients[client_mac].rssi_count + 1
        
        if not stats.clients[client_mac].rssi_min or rssi < stats.clients[client_mac].rssi_min then
          stats.clients[client_mac].rssi_min = rssi
        end
        if not stats.clients[client_mac].rssi_max or rssi > stats.clients[client_mac].rssi_max then
          stats.clients[client_mac].rssi_max = rssi
        end
      end
      
      if retry == 1 then
        stats.clients[client_mac].retries = stats.clients[client_mac].retries + 1
      end
      
      -- Link client to BSSID
      if bssid and stats.bssids[bssid] then
        stats.bssids[bssid].clients[client_mac] = true
      end
    end
  end
  
  function tap.draw()
    -- Nothing to draw
  end
  
  function tap.reset()
    -- Reset called when retap is needed
  end
  
  -- Retap packets
  retap_packets()
  
  -- Remove tap
  tap:remove()
  
  return stats
end


------------------------------------------------------------
-- Detailed Report Generation with Cover Page and TOC
------------------------------------------------------------
local function generate_detailed_report_internal()
  local tw = TextWindow.new("WiFi Reporter - Detailed Report")
  tw:set_editable(false)
  
  tw:append("WiFi Reporter - Detailed Report\n")
  tw:append(string.rep("=", 60) .. "\n\n")
  tw:append("Collecting WiFi statistics...\n")
  
  local stats = collect_wifi_statistics()
  local paper = current_paper_size
  
  -- Read configuration for cover page
  local config = read_config_files()
  
  -- Define TOC items (page numbers are estimates based on typical content)
  local toc_items = {
    {title = "1. PCAP Summary", page = 2},
    {title = "2. Top 10 MAC Addresses by Frames", page = 2},
    {title = "3. RSSI Distribution by Frames", page = 3},
    {title = "4. SNR Distribution by Frames", page = 3},
    {title = "5. Channel Usage", page = 4},
    {title = "6. MCS Usage (802.11n/ac)", page = 4},
    {title = "7. Frame Type Distribution", page = 5},
    {title = "8. Deauth/Disassoc Reasons", page = 5},
    {title = "9. Retry Analysis", page = 6},
    {title = "10. Top Airtime Talkers", page = 6}
  }
  
  -- Generate cover page
  local cover_svg = generate_cover_page(paper, config, toc_items)
  
  -- Generate content pages
  local out = {}
  local add = function(s) table.insert(out, s) end
  
  local y_pos = 50
  
  -- Title (centered and black)
  add(string.format('<text x="%d" y="%d" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="24" font-weight="700" fill="#000000">WiFi Analysis Report</text>\n', 
    paper.width / 2, y_pos))
  y_pos = y_pos + 30
  
  add(string.format('<text x="%d" y="%d" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-size="12" fill="#666">Generated: %s</text>\n',
    paper.width / 2, y_pos, os.date("%Y-%m-%d %H:%M:%S")))
  y_pos = y_pos + 50
  
  -- Section 1: PCAP Summary
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">1. PCAP Summary</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local summary_start_y = y_pos  -- Save starting position for right column
  
  -- Left column: Basic statistics
  -- Time range
  if stats.first_time and stats.last_time then
    local duration = stats.last_time - stats.first_time
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Capture Duration: <tspan font-weight="700">%.2f seconds</tspan></text>\n',
      y_pos, duration))
    y_pos = y_pos + 18
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Start: <tspan font-weight="700">%s</tspan></text>\n',
      y_pos, os.date("%Y-%m-%d %H:%M:%S", math.floor(stats.first_time))))
    y_pos = y_pos + 18
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">End: <tspan font-weight="700">%s</tspan></text>\n',
      y_pos, os.date("%Y-%m-%d %H:%M:%S", math.floor(stats.last_time))))
    y_pos = y_pos + 18
  end
  
  add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Total Packets: <tspan font-weight="700">%d</tspan></text>\n',
    y_pos, stats.total_packets))
  y_pos = y_pos + 18
  add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Total Bytes: <tspan font-weight="700">%s</tspan></text>\n',
    y_pos, format_bytes(stats.total_bytes)))
  y_pos = y_pos + 18
  
  -- Right column: Discovered SSIDs
  local right_x = paper.width / 2 + 50  -- Position right column
  local right_y = summary_start_y
  
  -- Collect unique SSIDs (filter out broadcast addresses)
  local ssid_list = {}
  local ssid_set = {}
  for bssid, bstats in pairs(stats.bssids) do
    if bstats.ssid and bstats.ssid ~= "" and not ssid_set[bstats.ssid] and bssid ~= "ff:ff:ff:ff:ff:ff" then
      ssid_set[bstats.ssid] = true
      table.insert(ssid_list, {ssid = bstats.ssid, bssid = bssid})
    end
  end
  table.sort(ssid_list, function(a,b) return a.ssid < b.ssid end)
  
  if #ssid_list > 0 then
    add(string.format('<text x="%.1f" y="%d" font-family="Arial" font-size="12" fill="#555" font-weight="700">Discovered SSIDs:</text>\n',
      right_x, right_y))
    right_y = right_y + 20
    
    for i, item in ipairs(ssid_list) do
      add(string.format('<text x="%.1f" y="%d" font-family="Arial" font-size="11" fill="#555">• %s</text>\n',
        right_x, right_y, xml_escape(item.ssid)))
      right_y = right_y + 16
      
      -- Add BSSID below SSID in smaller, lighter text
      add(string.format('<text x="%.1f" y="%d" font-family="Arial" font-size="9" fill="#888">  %s</text>\n',
        right_x + 10, right_y, item.bssid))
      right_y = right_y + 18
    end
  else
    add(string.format('<text x="%.1f" y="%d" font-family="Arial" font-size="11" fill="#888" font-style="italic">No SSIDs discovered</text>\n',
      right_x, right_y))
    right_y = right_y + 20
  end
  
  -- Use the larger of left or right column heights
  y_pos = math.max(y_pos, right_y) + 20
  
  -- Check if we need a page break before Section 2 (pie chart ~320px)
  y_pos = check_page_break(y_pos, 320, paper, add)
  
  -- Section 2: Top MAC Addresses as Pie Chart
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">2. Top 10 MAC Addresses by Frames</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local top_macs = {}
  for mac, cstats in pairs(stats.clients) do
    table.insert(top_macs, {label = mac, value = cstats.frames})
  end
  table.sort(top_macs, function(a,b) return a.value > b.value end)
  
  -- Take top 10 for pie chart and annotate with vendor/AP info
  local top_10_macs = {}
  for i = 1, math.min(10, #top_macs) do
    local mac_entry = top_macs[i]
    local label = mac_entry.label
    
    -- Get vendor information
    local vendor = get_mac_vendor(mac_entry.label, stats)
    
    -- Check if this MAC appears as a BSSID (Access Point)
    local is_ap = false
    for bssid, bstats in pairs(stats.bssids) do
      if bssid == mac_entry.label then
        is_ap = true
        -- Add SSID and vendor if available
        if bstats.ssid and bstats.ssid ~= "" then
          if vendor then
            label = mac_entry.label .. " (" .. vendor .. " - AP: " .. bstats.ssid .. ")"
          else
            label = mac_entry.label .. " (AP: " .. bstats.ssid .. ")"
          end
        else
          if vendor then
            label = mac_entry.label .. " (" .. vendor .. " - AP)"
          else
            label = mac_entry.label .. " (AP)"
          end
        end
        break
      end
    end
    
    -- If not an AP, just add vendor
    if not is_ap and vendor then
      label = mac_entry.label .. " (" .. vendor .. ")"
    end
    
    table.insert(top_10_macs, {label = label, value = mac_entry.value})
  end
  
  if #top_10_macs > 0 then
    -- Adjusted position for legend on the right
    add(generate_pie_chart(top_10_macs, "", paper.width/3, y_pos + 120, 100, true))
    y_pos = y_pos + 280
  end
  y_pos = y_pos + 30
  
  -- Check if we need a page break before Section 3 (RSSI chart + legend ~420px)
  y_pos = check_page_break(y_pos, 420, paper, add)
  
  -- Section 3: RSSI Distribution
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">3. RSSI Distribution by Frames</text>\n', y_pos))
  y_pos = y_pos + 25
  add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666" font-style="italic">RSSI (Received Signal Strength Indicator) measures signal power in dBm. Higher values (closer to 0) indicate stronger signals.</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local rssi_data = dict_to_sorted_array(stats.phy.rssi_samples, 15)
  if #rssi_data > 0 then
    add(generate_rssi_bar_chart(rssi_data, "RSSI (dBm)", 50, y_pos, paper.width - 100, 250, true))
    y_pos = y_pos + 280
    
    -- RSSI Legend
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="10" fill="#555" font-weight="700">Signal Quality Guide:</text>\n', y_pos))
    y_pos = y_pos + 18
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">-50 dBm or higher = <tspan fill="#4CAF50" font-weight="700">Excellent</tspan></text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">-60 to -50 dBm = <tspan fill="#8BC34A" font-weight="700">Good</tspan></text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">-70 to -60 dBm = <tspan fill="#FFC107" font-weight="700">Fair</tspan></text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">Below -70 dBm = <tspan fill="#F44336" font-weight="700">Weak</tspan></text>\n', y_pos))
    y_pos = y_pos + 30
  else
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666">No RSSI data available</text>\n', y_pos))
    y_pos = y_pos + 40
  end
  
  -- Check if we need a page break before Section 4 (SNR chart + legend ~420px)
  y_pos = check_page_break(y_pos, 420, paper, add)
  
  -- Section 4: SNR Distribution
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">4. SNR Distribution by Frames</text>\n', y_pos))
  y_pos = y_pos + 25
  add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666" font-style="italic">SNR (Signal-to-Noise Ratio) measures signal quality relative to background noise. Higher SNR values indicate cleaner signals.</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local snr_data = dict_to_sorted_array(stats.phy.snr_samples, 15)
  if #snr_data > 0 then
    add(generate_snr_bar_chart(snr_data, "SNR (dB)", 50, y_pos, paper.width - 100, 250, true))
    y_pos = y_pos + 280
    
    -- SNR Legend
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="10" fill="#555" font-weight="700">SNR Quality Guide:</text>\n', y_pos))
    y_pos = y_pos + 18
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">40+ dB = <tspan fill="#4CAF50" font-weight="700">Excellent</tspan> (ideal for high throughput)</text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">25-40 dB = <tspan fill="#8BC34A" font-weight="700">Good</tspan> (reliable for most applications)</text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">15-25 dB = <tspan fill="#FFC107" font-weight="700">Fair</tspan> (may experience some issues)</text>\n', y_pos))
    y_pos = y_pos + 15
    add(string.format('<text x="80" y="%d" font-family="Arial" font-size="9" fill="#555">Below 15 dB = <tspan fill="#F44336" font-weight="700">Poor</tspan> (expect connectivity problems)</text>\n', y_pos))
    y_pos = y_pos + 50  -- Extra space before next section
  else
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666">No SNR data available (requires noise floor)</text>\n', y_pos))
    y_pos = y_pos + 50  -- Extra space before next section
  end
  
  -- Check if we need a page break before Section 5 (pie chart ~320px)
  y_pos = check_page_break(y_pos, 320, paper, add)
  
  -- Section 5: Channel Usage
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">5. Channel Usage</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local chan_data = dict_to_sorted_array(stats.phy.channels, 10)
  if #chan_data > 0 then
    -- Add "Channel" prefix to labels for clarity in legend
    for _, item in ipairs(chan_data) do
      item.label = "Channel " .. item.label
    end
    -- Adjusted position to accommodate legend on the right
    add(generate_pie_chart(chan_data, "", paper.width/3, y_pos + 120, 100, true))
    y_pos = y_pos + 280
  end
  
  -- Check if we need a page break before Section 6 (charts ~350px)
  y_pos = check_page_break(y_pos, 350, paper, add)
  
  -- Section 6: MCS Usage
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">6. MCS Usage (802.11n/ac)</text>\n', y_pos))
  y_pos = y_pos + 25
  add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666" font-style="italic">MCS (Modulation and Coding Scheme) indicates data rate capabilities. Higher MCS values support faster speeds but require better signal quality.</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local mcs_data = dict_to_sorted_array(stats.phy.mcs_usage, 10)
  local vht_mcs_data = dict_to_sorted_array(stats.phy.vht_mcs_usage, 10)
  
  if #mcs_data > 0 then
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555" font-weight="700">HT MCS (802.11n)</text>\n', y_pos))
    y_pos = y_pos + 20
    add(generate_bar_chart(mcs_data, "", 50, y_pos, paper.width - 100, 200, true))
    y_pos = y_pos + 240
  end
  
  if #vht_mcs_data > 0 then
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555" font-weight="700">VHT MCS (802.11ac)</text>\n', y_pos))
    y_pos = y_pos + 20
    add(generate_bar_chart(vht_mcs_data, "", 50, y_pos, paper.width - 100, 200, true))
    y_pos = y_pos + 240
  end
  
  if #mcs_data == 0 and #vht_mcs_data == 0 then
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666">No MCS data available (legacy rates only)</text>\n', y_pos))
    y_pos = y_pos + 40
  end
  
  -- Check if we need a page break before Section 7 (pie chart + table ~550px)
  y_pos = check_page_break(y_pos, 550, paper, add)
  
  -- Section 7: Frame Type Distribution
  add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">7. Frame Type Distribution</text>\n', y_pos))
  y_pos = y_pos + 30
  
  local frame_data = {
    {label = "Management", value = stats.mac.frame_types.mgmt},
    {label = "Control", value = stats.mac.frame_types.control},
    {label = "Data", value = stats.mac.frame_types.data}
  }
  add(generate_pie_chart(frame_data, "", paper.width/3, y_pos + 120, 100, true))
  y_pos = y_pos + 280
  
  -- Check if we need a page break before Section 7.1 (table ~270px)
  y_pos = check_page_break(y_pos, 270, paper, add)
  
  -- Add 802.11 Message Types table
  add(string.format('<text x="60" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="14" font-weight="700" fill="#2C7BB6">7.1 Top 10 802.11 Message Types</text>\n', y_pos))
  y_pos = y_pos + 25
  
  -- Convert frame_subtypes to readable names
  local subtype_list = {}
  for key, count in pairs(stats.mac.frame_subtypes) do
    -- Parse "type-subtype" format
    local type_num, subtype_num = key:match("(%d+)%-(%d+)")
    if type_num and subtype_num then
      type_num = tonumber(type_num)
      subtype_num = tonumber(subtype_num)
      local name = get_frame_type_name(type_num, subtype_num)
      table.insert(subtype_list, {name = name, count = count})
    end
  end
  table.sort(subtype_list, function(a,b) return a.count > b.count end)
  
  -- Take top 10
  local top_10_subtypes = {}
  for i = 1, math.min(10, #subtype_list) do
    table.insert(top_10_subtypes, subtype_list[i])
  end
  
  if #top_10_subtypes > 0 then
    -- Table header
    add(string.format('<rect x="60" y="%d" width="%d" height="20" fill="#e8f4f8" stroke="#2C7BB6" stroke-width="1"/>\n',
      y_pos, paper.width - 120))
    add(string.format('<text x="70" y="%d" font-family="Arial" font-size="11" font-weight="700" fill="#111">Message Type</text>\n',
      y_pos + 14))
    add(string.format('<text x="%d" y="%d" font-family="Arial" font-size="11" font-weight="700" fill="#111" text-anchor="end">Frame Count</text>\n',
      paper.width - 130, y_pos + 14))
    y_pos = y_pos + 20
    
    -- Table rows
    for i, item in ipairs(top_10_subtypes) do
      local row_y = y_pos + (i-1) * 22
      
      -- Alternating row background
      if i % 2 == 0 then
        add(string.format('<rect x="60" y="%d" width="%d" height="22" fill="#f9f9f9"/>\n',
          row_y, paper.width - 120))
      end
      
      -- Row border
      add(string.format('<line x1="60" y1="%d" x2="%d" y2="%d" stroke="#ddd" stroke-width="0.5"/>\n',
        row_y, paper.width - 60, row_y))
      
      -- Message type name
      add(string.format('<text x="70" y="%d" font-family="Arial" font-size="10" fill="#333">%s</text>\n',
        row_y + 14, xml_escape(item.name)))
      
      -- Frame count
      add(string.format('<text x="%d" y="%d" font-family="Arial" font-size="10" fill="#333" text-anchor="end">%d</text>\n',
        paper.width - 130, row_y + 14, item.count))
    end
    
    -- Bottom border
    local bottom_y = y_pos + #top_10_subtypes * 22
    add(string.format('<line x1="60" y1="%d" x2="%d" y2="%d" stroke="#2C7BB6" stroke-width="1"/>\n',
      bottom_y, paper.width - 60, bottom_y))
    
    y_pos = bottom_y + 30
  else
    add(string.format('<text x="70" y="%d" font-family="Arial" font-size="11" fill="#666">No frame subtype data available</text>\n', y_pos))
    y_pos = y_pos + 40
  end
  
  -- Check if we need a page break before Section 8 (needs ~350px if section appears)
  -- Increased from 350 to 400 to account for potential message types table above
  y_pos = check_page_break(y_pos, 400, paper, add)
  
  -- Section 8: Deauth/Disassoc Reasons
  if stats.assoc.deauth > 0 or stats.assoc.disassoc > 0 then
    add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">8. Deauth/Disassoc Reasons</text>\n', y_pos))
    y_pos = y_pos + 25
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666" font-style="italic">Deauthentication and Disassociation events indicate why clients were disconnected from access points.</text>\n', y_pos))
    y_pos = y_pos + 30
    
    local reason_data = dict_to_sorted_array(stats.assoc.reason_codes, 10)
    if #reason_data > 0 then
      local reason_names = {
        [1] = "Unspecified",
        [2] = "Previous auth invalid",
        [3] = "Leaving BSS",
        [4] = "Inactivity",
        [5] = "AP overloaded",
        [6] = "Class 2 frame error",
        [7] = "Class 3 frame error",
        [8] = "Disassoc leaving",
        [15] = "4-way handshake timeout",
        [23] = "802.1X auth failed"
      }
      
      for _, item in ipairs(reason_data) do
        local code = tonumber(item.label)
        if code and reason_names[code] then
          item.label = string.format("%d: %s", code, reason_names[code])
        else
          item.label = "Code " .. item.label
        end
      end
      
      add(generate_pie_chart(reason_data, "", paper.width/3, y_pos + 120, 100, true))
      y_pos = y_pos + 280
    end
  end
  
  -- Check if we need a page break before Section 9 (needs ~150px)
  y_pos = check_page_break(y_pos, 150, paper, add)
  
  -- Section 9: Retry Analysis
  if stats.mac.total_data_frames > 0 then
    add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">9. Retry Analysis</text>\n', y_pos))
    y_pos = y_pos + 30
    
    local retry_rate = (stats.mac.retry_count / stats.mac.total_data_frames) * 100
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Total Data Frames: <tspan font-weight="700">%d</tspan></text>\n',
      y_pos, stats.mac.total_data_frames))
    y_pos = y_pos + 20
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Retries: <tspan font-weight="700">%d</tspan></text>\n',
      y_pos, stats.mac.retry_count))
    y_pos = y_pos + 20
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="12" fill="#555">Retry Rate: <tspan font-weight="700">%.2f%%</tspan></text>\n',
      y_pos, retry_rate))
    y_pos = y_pos + 40
  end
  
  -- Check if we need a page break before Section 10 (chart + legend ~380px)
  y_pos = check_page_break(y_pos, 380, paper, add)
  
  -- Section 10: Top Airtime Talkers
  if stats.airtime.total_estimated > 0 then
    add(string.format('<text x="50" y="%d" font-family="Arial, Helvetica, sans-serif" font-size="18" font-weight="700" fill="#2C7BB6">10. Top Airtime Talkers</text>\n', y_pos))
    y_pos = y_pos + 25
    
    local total_ms = stats.airtime.total_estimated / 1000
    local total_sec = total_ms / 1000
    add(string.format('<text x="60" y="%d" font-family="Arial" font-size="11" fill="#666" font-style="italic">Airtime shows estimated transmission time in milliseconds. Total airtime: %.2f seconds</text>\n', 
      y_pos, total_sec))
    y_pos = y_pos + 30
    
    local airtime_clients = {}
    for mac, airtime_us in pairs(stats.airtime.by_client) do
      local airtime_ms = airtime_us / 1000
      local label = mac
      
      -- Get vendor information
      local vendor = get_mac_vendor(mac, stats)
      
      -- Check if this MAC is an AP with SSID
      local is_ap = false
      for bssid, bstats in pairs(stats.bssids) do
        if bssid == mac and bstats.ssid and bstats.ssid ~= "" then
          is_ap = true
          if vendor then
            label = mac .. " (" .. vendor .. " - " .. bstats.ssid .. ")"
          else
            label = mac .. " (" .. bstats.ssid .. ")"
          end
          break
        end
      end
      
      -- If not an AP, just add vendor
      if not is_ap and vendor then
        label = mac .. " (" .. vendor .. ")"
      end
      
      table.insert(airtime_clients, {label = label, value = math.floor(airtime_ms)})
    end
    table.sort(airtime_clients, function(a,b) return a.value > b.value end)
    
    local top_airtime = {}
    for i = 1, math.min(10, #airtime_clients) do
      table.insert(top_airtime, airtime_clients[i])
    end
    
    if #top_airtime > 0 then
      add(generate_bar_chart(top_airtime, "", 50, y_pos, paper.width - 100, 280, true, true))
      y_pos = y_pos + 300  -- Space for chart + vertical MAC address labels
      
      -- Airtime legend
      add(string.format('<text x="60" y="%d" font-family="Arial" font-size="10" fill="#555" font-weight="700">Note: Values shown in milliseconds (ms). 1000 ms = 1 second</text>\n', y_pos))
      y_pos = y_pos + 30
    end
  end
  
  local final_height = y_pos + 50
  
  -- Now we need to create multi-page PDF properly
  tw:append("Report content generated\n")
  tw:append(string.format("Total height: %d px (%.1f pages)\n", final_height, final_height / paper.height))
  
  -- Save content SVG
  local content_svg = table.concat(out)
  
  -- Create a complete SVG file for viewing
  local complete_svg = string.format(
    '<?xml version="1.0" encoding="UTF-8"?>\n' ..
    '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n' ..
    '<svg version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d">\n' ..
    '<rect x="0" y="0" width="100%%" height="100%%" fill="white"/>\n',
    paper.width, final_height)
  complete_svg = complete_svg .. content_svg .. '</svg>\n'
  
  -- Save complete SVG to temp file
  local svg_path = tmp_svg()
  local svg_fh = io.open(svg_path, "wb")
  if svg_fh then
    svg_fh:write(complete_svg)
    svg_fh:close()
    tw:append("SVG saved to: " .. svg_path .. "\n")
  end
  
  local tools = detect_converters()
  tw:append("\nConverters detected:\n")
  tw:append("  rsvg-convert: "..(tools.rsvg or "not found").."\n")
  tw:append("  inkscape    : "..(tools.inkscape or "not found").."\n")
  tw:append("  pdfunite    : "..(tools.pdfunite or "not found").."\n\n")
  
  tw:add_button("Export Multi-page PDF", function()
    export_multipage_pdf(cover_svg, content_svg, final_height, tw, tools, paper)
  end)
  
  tw:add_button("Open SVG", function()
    if not try_open_in_browser(svg_path) then
      tw:append("Could not auto-open; open the file manually: " .. svg_path .. "\n")
    end
  end)
end

------------------------------------------------------------
-- Wrapper functions for detailed report with different paper sizes
------------------------------------------------------------
local function generate_detailed_report_a4()
  current_paper_size = PAPER_SIZES.A4
  generate_detailed_report_internal()
end

local function generate_detailed_report_legal()
  current_paper_size = PAPER_SIZES.LEGAL
  generate_detailed_report_internal()
end

------------------------------------------------------------
-- Check if PacketReporter is installed
------------------------------------------------------------
local function check_packet_reporter_installed()
  -- Try to detect if PacketReporter menu exists
  -- This is a heuristic check - we'll look for common plugin paths
  local plugin_name = "packet_reporter.lua"
  local home = get_home_dir()
  local check_paths = {
    home .. "/.local/lib/wireshark/plugins/" .. plugin_name,
    home .. "/.wireshark/plugins/" .. plugin_name,
    "/usr/lib/wireshark/plugins/" .. plugin_name,
    "/usr/local/lib/wireshark/plugins/" .. plugin_name
  }
  
  for _, path in ipairs(check_paths) do
    local f = io.open(path, "r")
    if f then
      f:close()
      return true
    end
  end
  return false
end

------------------------------------------------------------
-- Menu Registration
------------------------------------------------------------
-- Check if PacketReporter is installed
local packet_reporter_installed = check_packet_reporter_installed()

if packet_reporter_installed then
  -- Register under PacketReporter menu as items 4 and 5
  register_menu("PacketReporter/4. WiFi Report (A4)", generate_detailed_report_a4, MENU_TOOLS_UNSORTED)
  register_menu("PacketReporter/5. WiFi Report (Legal)", generate_detailed_report_legal, MENU_TOOLS_UNSORTED)
else
  -- Register as standalone WiFiReporter menu
  register_menu("WiFiReporter/1. Detailed Report (A4)", generate_detailed_report_a4, MENU_TOOLS_UNSORTED)
  register_menu("WiFiReporter/2. Detailed Report (Legal)", generate_detailed_report_legal, MENU_TOOLS_UNSORTED)
end
