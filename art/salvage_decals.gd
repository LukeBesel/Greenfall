extends RefCounted
## A single small sheet of original enamel signs and screen prints. These ride
## on the actual mesh faces. Draw the artwork once and filter it through mips.
enum { SPEAKER, TAPE, DIAL, BOLT, SODA, SMILE, RECYCLE, BOARD, WOOD, TAG, VENTS, CAUTION }


static func sheet() -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="768" viewBox="0 0 400 300">'
	svg += """<defs>
	<radialGradient id="speaker"><stop stop-color="#171c24"/><stop offset=".6" stop-color="#3c4141"/><stop offset=".86" stop-color="#141d24"/><stop offset="1" stop-color="#43433e"/></radialGradient>
	<linearGradient id="tube" x2=".35" y2="1"><stop stop-color="#467172"/><stop offset=".44" stop-color="#17373d"/><stop offset="1" stop-color="#0c202b"/></linearGradient>
	<linearGradient id="shell" x2=".6" y2="1"><stop stop-color="#ffd06b"/><stop offset=".35" stop-color="#b25216"/><stop offset=".8" stop-color="#e38c26"/><stop offset="1" stop-color="#8b390d"/></linearGradient>
	</defs>
	<g fill="none" stroke-linecap="round" stroke-linejoin="round">
	<circle cx="50" cy="50" r="50" fill="url(#speaker)"/>
	<circle cx="50" cy="50" r="45" stroke="#968e78" stroke-width="1.4"/>
	<circle cx="50" cy="50" r="37" stroke="#191e22" stroke-width="4"/>"""
	for y: int in range(9, 95, 5):
		for x: int in range(8 + y % 2 * 2, 95, 5):
			if Vector2(x - 50, y - 50).length() < 39.0:
				svg += '<circle cx="%d" cy="%d" r="1.7" fill="#10161b"/>' % [x, y]
	svg += """<circle cx="50" cy="50" r="16" stroke="#080e17" stroke-width="5" fill="#525055"/>
	<circle cx="50" cy="50" r="11" fill="#b99771"/>
	<path d="M45 45 Q46 43 53 44" stroke="#fae2b0" stroke-width="3"/>
	<g transform="translate(100 0)">
	<rect x="0" y="0" width="100" height="100" rx="5" fill="url(#shell)"/>
	<path d="M15 0 L28 100 H49 L35 0 M40 0 L54 100 H63 L46 0" fill="#ffe273" opacity=".3"/>
	<circle cx="30" cy="51" r="19" fill="#61300f"/><circle cx="71" cy="51" r="18" fill="#58270d"/>
	<path d="M7 10 L95 8 L94 57 L84 76 H8 Z" fill="#ffebbf"/>
	<path d="M11 67 H88 M11 71 H86" stroke="#c24f2b" stroke-width="2"/>
	<path d="M14 31 L18 17 L19 25 L25 16 L22 32 M29 21 L27 29 M30 15 L30 16 M32 20 L38 30 M40 21 L32 30 M45 17 L67 14 M59 12 L51 29 M59 28 Q63 14 69 25 Q65 32 61 27 M72 22 L70 30 M78 21 L76 28 M70 27 Q76 18 80 22 L89 27" stroke="#3e393d" stroke-width="1.7"/>
	<rect x="16" y="37" width="70" height="27" rx="10" fill="#5c391c"/>
	<path d="M39 43 H61 V58 H39Z" fill="#d68d35"/>
	<path d="M49 42 V58" stroke="#fff1b6" stroke-width="2"/>"""
	for x: int in [28, 73]:
		svg += '<circle cx="%d" cy="50" r="10" fill="#e2dbc7"/><circle cx="%d" cy="50" r="6" fill="#2d2520" stroke="#664a2e" stroke-width="3" stroke-dasharray="3 3"/>' % [x, x]
	svg += """<path d="M14 98 L22 81 H78 L87 98Z" stroke="#763817" stroke-width="2"/>
	<path d="M30 91 H31 M45 89 H46 M55 89 H56 M70 91 H71" stroke="#462618" stroke-width="6"/>
	<path d="M4 5 H5 M94 5 H95 M4 94 H5 M94 94 H95" stroke="#d5bc88" stroke-width="4"/>
	</g>
	<g transform="translate(200 0)">
	<rect x="0" y="0" width="100" height="100" fill="#132e3a"/>
	<path d="M4 66 H96" stroke="#f89b32" stroke-width="5"/>"""
	for n: int in 22:
		svg += '<path d="M%d 55 V%d" stroke="#f1d7ab" stroke-width="1.8"/>' % [7 + n * 4, 8 if n % 5 == 0 else 31]
	svg += """<path d="M61 4 V91" stroke="#ef5725" stroke-width="3"/>
	<path d="M5 77 H48 M5 87 H28 M77 84 H93" stroke="#acc4bc" stroke-width="4"/></g>
	<g transform="translate(300 0)">
	<path d="M49 5 L95 90 H5Z" stroke="#262124" stroke-width="6" fill="#efb931"/>
	<path d="M46 28 H65 L52 48 H66 L34 79 L44 57 H32Z" fill="#25262a"/></g>
	<g transform="translate(0 100)">
	<path d="M1 0 H99 V100 H1Z" fill="#be3e24"/>
	<path d="M0 16 Q51 34 100 4 M0 70 Q50 95 100 70" stroke="#f9d7ae" stroke-width="6"/>
	<path d="M29 57 Q61 12 66 35 T29 57 Q58 31 60 59 T80 39 M25 64 L71 54" stroke="#ffedba" stroke-width="6"/></g>
	<g transform="translate(100 100)">
	<rect x="0" y="0" width="100" height="100" rx="9" fill="url(#tube)"/>
	<path d="M34 40 V50 M66 40 V50" stroke="#8cffdd" stroke-width="8"/>
	<path d="M38 63 Q50 80 62 63" stroke="#94ffdb" stroke-width="5"/>
	<path d="M15 60 H22 M78 60 H85" stroke="#f49c79" stroke-width="4"/>
	<path d="M9 26 Q9 8 25 8 L60 7 Q20 12 9 26" fill="#bcf2e5" opacity=".48"/>"""
	for y: int in range(4, 100, 4):
		svg += '<path d="M5 %d H95" stroke="#befcd5" opacity=".11"/>' % y
	svg += """</g>
	<g transform="translate(250 150)" fill="#d85526">
	<path id="a" d="M-31 -18 L-17 -40 Q-12 -47 0 -39 L15 -15 L24 -20 L22 5 L0 -6 L8 -10 L-2 -26 L-14 -8Z"/>
	<path transform="rotate(120)" d="M-31 -18 L-17 -40 Q-12 -47 0 -39 L15 -15 L24 -20 L22 5 L0 -6 L8 -10 L-2 -26 L-14 -8Z"/>
	<path transform="rotate(240)" d="M-31 -18 L-17 -40 Q-12 -47 0 -39 L15 -15 L24 -20 L22 5 L0 -6 L8 -10 L-2 -26 L-14 -8Z"/></g>
	<g transform="translate(300 100)">
	<rect x="0" y="0" width="100" height="100" fill="#227160"/>
	<path d="M5 5 L28 10 V43 L47 68 V97 M8 68 H22 V48 L14 43 V25 M80 4 V19 L58 41 V62 H94 M88 28 L74 40 V72 H56 V99" stroke="#c8aa5e" stroke-width="2"/>
	<path d="M32 22 H63 V54 H32Z M8 73 H26 V91 H8Z M69 78 H90 V91 H69Z" fill="#203134"/>
	<path d="M4 9 H14 M5 15 H15 M39 28 H52 M39 33 H46" stroke="#f3e5aa" stroke-width="2"/></g>
	<g transform="translate(0 200)" stroke="#754930" stroke-width="2">
	<path d="M-1 22 H101 M0 52 L100 49 M2 74 H97"/>
	<path d="M8 38 Q43 32 72 36 T94 34 M9 42 Q46 37 92 42 M24 15 Q32 11 75 13 M19 61 Q49 62 81 57 M22 69 Q38 63 84 64 M20 80 H70" opacity=".55"/>
	<circle cx="50" cy="50" r="44" stroke-width="1"/>
	<path d="M24 25 H26 M72 26 H74 M24 75 H26 M74 75 H76" stroke="#3f3329" stroke-width="5"/></g>
	<g transform="translate(100 200)">
	<path d="M2 8 L99 1 L96 97 L2 98Z" fill="#dfc997"/>
	<path d="M6 16 L95 11" stroke="#c95522" stroke-width="9"/>
	<path d="M8 30 H61 M8 43 H43 M8 53 H75 M8 84 H40" stroke="#624935" stroke-width="5"/>
	<path d="M50 61 H93 V92 H50Z" fill="#332f2e"/>
	<path d="M54 62 V92 M58 62 V92 M65 62 V92 M69 62 V92 M78 62 V92 M86 62 V92" stroke="#eee2bc" stroke-width="2"/></g>
	<g transform="translate(200 200)" stroke="#302c27" stroke-width="6">"""
	for n: int in 10:
		svg += '<path d="M%d 9 V92"/>' % (5 + n * 10)
	svg += """</g><g transform="translate(300 200)">
	<rect x="0" y="0" width="100" height="100" fill="#e9a422"/>
	<path d="M0 100 L10 0 H20 L10 100 H20 L30 0 H40 L30 100 H40 L50 0 H60 L50 100 H60 L70 0 H80 L70 100 H80 L90 0 H100 L90 100Z" fill="#28292b"/>
	</g></g></svg>"""
	var image := Image.new()
	var result := image.load_svg_from_string(svg)
	assert(result == OK)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
