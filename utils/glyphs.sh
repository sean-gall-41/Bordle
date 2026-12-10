# glyphs.sh - draw big half-block letters inside Bordle board cells.
# Source this from your main script:  source glyphs.sh
#
# Cell size (interior rows / columns) defaults to GAME_BOARD_CELL_HEIGHT /
# GAME_BOARD_CELL_WIDTH; draw_glyph and clear_cell also take it as optional args.
#
# GLYPH_SCALE=fit      stretch to fill the cell as much as possible (default)
# GLYPH_SCALE=integer  only whole-number scaling: crisper strokes, more margin

: "${GLYPH_SCALE:=fit}"

# 5x7 bitmap font, one string per letter, rows separated by spaces.
declare -A FONT=(
  [a]=".###. #...# #...# ##### #...# #...# #...#"
  [b]="####. #...# #...# ####. #...# #...# ####."
  [c]=".###. #...# #.... #.... #.... #...# .###."
  [d]="####. #...# #...# #...# #...# #...# ####."
  [e]="##### #.... #.... ####. #.... #.... #####"
  [f]="##### #.... #.... ####. #.... #.... #...."
  [g]=".###. #...# #.... #.### #...# #...# .####"
  [h]="#...# #...# #...# ##### #...# #...# #...#"
  [i]=".###. ..#.. ..#.. ..#.. ..#.. ..#.. .###."
  [j]="..### ...#. ...#. ...#. ...#. #..#. .##.."
  [k]="#...# #..#. #.#.. ##... #.#.. #..#. #...#"
  [l]="#.... #.... #.... #.... #.... #.... #####"
  [m]="#...# ##.## #.#.# #.#.# #...# #...# #...#"
  [n]="#...# #...# ##..# #.#.# #..## #...# #...#"
  [o]=".###. #...# #...# #...# #...# #...# .###."
  [p]="####. #...# #...# ####. #.... #.... #...."
  [q]=".###. #...# #...# #...# #.#.# #..#. .##.#"
  [r]="####. #...# #...# ####. #.#.. #..#. #...#"
  [s]=".#### #.... #.... .###. ....# ....# ####."
  [t]="##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#.."
  [u]="#...# #...# #...# #...# #...# #...# .###."
  [v]="#...# #...# #...# #...# #...# .#.#. ..#.."
  [w]="#...# #...# #...# #.#.# #.#.# #.#.# .#.#."
  [x]="#...# #...# .#.#. ..#.. .#.#. #...# #...#"
  [y]="#...# #...# .#.#. ..#.. ..#.. ..#.. ..#.."
  [z]="##### ....# ...#. ..#.. .#... #.... #####"
)

declare -A GLYPH_CACHE=()   # "letter:h:w" -> rendered lines, newline-separated

# Is "virtual pixel" (x,y) of the cell lit? Sets REPLY to 0/1.
# Uses build_glyph's locals (rows, ox, oy, gw, gh, fw, fh) via bash's dynamic scoping.
_px() {
  local -i gx=$1-ox gy=$2-oy
  REPLY=0
  if ((gx >= 0 && gy >= 0 && gx < gw && gy < gh)) &&
    [[ ${rows[gy * fh / gh]:gx * fw / gw:1} == '#' ]]; then
    REPLY=1
  fi
}

# build_glyph LETTER H W  - render one letter for an HxW cell into GLYPH_CACHE.
build_glyph() {
  local ch=$1
  local -i ch_h=$2 ch_w=$3
  local key=$ch:$ch_h:$ch_w
  local -a rows=(${FONT[$ch]})
  local -i fw=5 fh=7
  # Each terminal cell = 2 virtual pixels stacked (upper/lower half),
  # so pixels are roughly square.
  local -i tw=ch_w th=ch_h*2
  local -i gw gh ox oy r x

  # Largest size with the font's 5:7 aspect that fits the cell.
  gh=th
  gw=(gh * fw + fh / 2)/fh
  if ((gw > tw)); then
    gw=tw
    gh=(gw * fh + fw / 2)/fw
  fi
  if [[ $GLYPH_SCALE == integer ]]; then
    local -i s=$((gw / fw < gh / fh ? gw / fw : gh / fh))
    gw=s*fw gh=s*fh
  fi

  # Cell too small for the bitmap: mark it so draw_glyph falls back to a plain letter.
  if ((gw < fw || gh < fh)) || [[ -z ${FONT[$ch]} ]]; then
    GLYPH_CACHE[$key]=""
    return
  fi

  # Centering offsets, in virtual pixels. Vertical centering gets
  # half-row precision for free.
  ox=(tw - gw)/2
  oy=(th - gh)/2

  local out="" line top
  for ((r = 0; r < ch_h; r++)); do
    line=""
    for ((x = 0; x < tw; x++)); do
      _px "$x" $((2 * r)); top=$REPLY
      _px "$x" $((2 * r + 1))
      case $top$REPLY in
      11) line+='█' ;;
      10) line+='▀' ;;
      01) line+='▄' ;;
      *) line+=' ' ;;
      esac
    done
    out+=$line$'\n'
  done
  GLYPH_CACHE[$key]=${out%$'\n'}
}

# draw_glyph ROW COL LETTER [H W]
#   ROW/COL are 0-based (same as tput cup) and point at the top-left interior
#   corner of the cell. Every column of the cell is written (spaces included),
#   so whatever background colour is set fills the whole cell.
draw_glyph() {
  local -i row=$1 col=$2 r
  local orig=$3 ch=${3,,}
  local -i h=${4:-$GAME_BOARD_CELL_HEIGHT} w=${5:-$GAME_BOARD_CELL_WIDTH}
  local key=$ch:$h:$w
  [[ -v GLYPH_CACHE[$key] ]] || build_glyph "$ch" "$h" "$w"

  if [[ -z ${GLYPH_CACHE[$key]} ]]; then   # too small: centred plain letter
    clear_cell "$row" "$col" "$h" "$w"
    printf '\e[%d;%dH%s' $((row + (h - 1) / 2 + 1)) $((col + (w - 1) / 2 + 1)) "$orig"
    return
  fi

  local -a lines
  mapfile -t lines <<<"${GLYPH_CACHE[$key]}"
  for ((r = 0; r < h; r++)); do
    printf '\e[%d;%dH%s' $((row + r + 1)) $((col + 1)) "${lines[r]}"
  done
}

# clear_cell ROW COL [H W]  - blank a cell's interior (uses current background colour).
clear_cell() {
  local -i row=$1 col=$2 r
  local -i h=${3:-$GAME_BOARD_CELL_HEIGHT} w=${4:-$GAME_BOARD_CELL_WIDTH}
  local blank
  printf -v blank '%*s' "$w" ''
  for ((r = 0; r < h; r++)); do
    printf '\e[%d;%dH%s' $((row + r + 1)) $((col + 1)) "$blank"
  done
}
