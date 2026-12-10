"""Streamline's logo, as SVG: a white S on a grey diagonal gradient (from logo.psd, beside this file).

The S is the logo's own lettering (Bauhaus 93, stacked), traced into a path so it stays sharp at every size and no
font has to ship. The trace is smoothed (the stacked letters leave tiny ripples), keeping the four sharp points. make_icons.py renders every icon file from this.
"""

# The S, in the 1024 x 1024 square, where the logo puts it (x 351 to 674, y 398 to 626).
S_PATH = "M427.9 398.2C427.3 398.5 425.7 398.7 423.4 398.9C422.2 399.0 420.3 399.3 419.2 399.4C418.2 399.6 416.6 399.8 415.8 399.9C383.3 404.1 358.1 427.4 355.1 456.0C353.9 466.6 354.6 476.8 356.9 485.0C363.5 508.2 379.3 518.9 420.8 528.4C423.3 529.0 424.3 529.2 430.0 530.5C431.5 530.8 433.7 531.3 434.7 531.6C435.8 531.8 437.6 532.2 438.6 532.4C439.7 532.7 441.8 533.1 443.3 533.5C444.8 533.8 446.3 534.1 446.5 534.2C457.4 536.3 470.3 541.0 476.6 545.1C477.6 545.8 480.4 548.5 480.9 549.3C481.1 549.6 481.4 550.0 481.5 550.1C481.7 550.3 481.9 550.7 482.0 551.0C482.1 551.2 482.3 551.6 482.4 551.7C482.9 552.3 483.1 553.1 482.9 553.5L482.8 553.6L467.7 553.7C459.4 553.7 436.0 553.8 415.7 553.8C395.5 553.8 372.7 553.9 365.1 553.9L351.3 554.0L351.2 554.2C350.9 554.6 351.0 560.8 351.4 562.7C351.4 563.1 351.6 564.5 351.8 565.9C355.8 596.2 381.1 618.9 417.0 624.1C418.0 624.3 419.4 624.5 420.2 624.6C420.9 624.8 422.6 625.0 423.9 625.1C425.2 625.2 427.4 625.4 428.7 625.5C430.0 625.6 431.9 625.8 433.0 625.9C435.8 626.1 593.0 626.1 595.6 625.9C596.6 625.8 598.5 625.6 599.7 625.5C601.0 625.4 603.1 625.2 604.3 625.1C605.6 625.0 607.2 624.8 607.9 624.6C608.7 624.5 610.1 624.2 611.0 624.1C643.8 619.3 667.0 598.6 673.0 568.9C673.2 567.8 673.5 566.7 673.7 566.4L674.0 565.8L674.0 557.2L674.0 548.6L673.7 548.0C673.5 547.6 673.2 546.4 673.0 545.4C667.7 519.4 653.0 506.5 618.7 497.9C615.9 497.2 613.3 496.6 603.9 494.4C603.0 494.1 601.6 493.8 600.8 493.6C600.0 493.4 596.9 492.7 594.1 492.0C591.2 491.3 588.2 490.6 587.6 490.4C586.9 490.3 584.1 489.6 581.3 488.9C561.9 484.3 553.7 481.4 549.0 477.5C547.5 476.3 545.0 473.6 545.0 473.2C545.0 473.1 544.8 472.8 544.6 472.4C544.3 472.1 544.1 471.6 544.0 471.3C543.9 471.0 543.7 470.6 543.5 470.4C543.1 469.9 543.0 469.3 543.3 469.1C543.5 469.1 566.5 469.0 605.0 469.0L666.5 468.9L666.7 468.8L666.9 468.6L666.9 467.6C666.9 466.6 666.7 465.4 666.3 462.4C666.2 461.6 666.1 460.3 666.0 459.5C665.1 449.6 660.3 437.3 654.0 428.8C643.4 414.5 622.5 402.8 602.2 399.9C601.2 399.7 599.8 399.5 599.0 399.4C598.3 399.2 596.8 399.0 595.7 398.9C593.5 398.7 592.7 398.6 591.8 398.2L591.2 398.0L509.7 398.0L428.3 398.0L427.9 398.2Z"

# The gradient: flat light grey in the bottom-left, darkening along a 47 degree line to the top-right corner.
LIGHT = "#f2f2f2"
DARK = "#5b5b5b"
GRADIENT = (213, 835, 998, -14)        # x1, y1, x2, y2 of the line it runs along


def svg(kind="full", scale=1.0):
    """kind: full (tile + S), background (tile only), foreground (S only, for Android's layered icon),
    mono (S only, white, for themed icons and notifications). scale shrinks the S about the centre; for the
    background it squeezes the gradient instead, so the part a launcher shows holds all of it."""
    head = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
    k = scale if kind == "background" else 1.0
    x1, y1, x2, y2 = (512 + (v - 512) * k for v in GRADIENT)
    defs = (f'<defs><linearGradient id="base" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'<stop offset="0" stop-color="{LIGHT}"/><stop offset="1" stop-color="{DARK}"/></linearGradient></defs>')
    tile = '<rect width="1024" height="1024" fill="url(#base)"/>'
    s = f'<path d="{S_PATH}" fill="#ffffff"/>'
    if scale != 1.0:
        s = f'<g transform="translate(512 512) scale({scale}) translate(-512 -512)">{s}</g>'
    if kind == "background":
        return head + defs + tile + "</svg>"
    if kind in ("foreground", "mono"):
        return head + s + "</svg>"
    return head + defs + tile + s + "</svg>"
