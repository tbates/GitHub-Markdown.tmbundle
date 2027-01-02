# Opt-in academic post-processing for the HTML the preview emits.
#
# Nothing here runs by default: a document opts in with front matter
# (`academic: true` in a leading --- block, stripped before rendering),
# or the TM_MARKDOWN_ACADEMIC environment variable can set the local
# default (explicit front matter wins over the environment either way).
# Without either, the preview is exactly stock behavior — alt text
# stays a fallback, References lists keep their bullets, and
# SmartyPants runs through the render mixin as before.
#
# Two promotions turn the flat HTML Redcarpet produces into the structure
# an author meant, without touching anything else:
#
# - A paragraph whose only content is an image with alt text is a figure
#   in Pandoc-style Markdown ("![Figure 1: ...](fig.png)"): the alt text
#   becomes the caption. Inline images and alt-less images stay as they
#   are, and a paragraph right after a figure that starts with a note
#   ("*Note.* ...") gets the md-figure-note class so it sits cleanly
#   under the figure.
# - A bullet list right after a "References" heading is a bibliography,
#   not a list of bullets: it gets the md-references class the hanging
#   indent rules in PreviewStyle hang off.
#
# The symbol helpers protect literal (c), (r) and (tm) from Redcarpet's
# SmartyPants pass, which would otherwise turn them into ©, ® and ™ —
# including the (c) in an inline "(a) ... (b) ... (c)" list. Smart quotes
# and dashes still apply: the pipeline protects the three tokens, runs
# SmartyPants, then puts the tokens back.
module PreviewDocument
  FIGURE_CLASS = "md-figure"
  NOTE_CLASS = "md-figure-note"
  REFERENCES_CLASS = "md-references"

  SYMBOL = /\((c|r|tm)\)/i
  SYMBOL_ENTITY = /&#40;(c|r|tm)&#41;/i

  FRONT_MATTER = /\A---[ \t]*\r?\n(.*?)\r?\n---[ \t]*\r?\n/m
  ACADEMIC_ON = /^[ \t]*academic[ \t]*:[ \t]*(?:true|yes|on)[ \t]*$/i

  module_function

  ACADEMIC_OFF = /^[ \t]*academic[ \t]*:[ \t]*(?:false|no|off)[ \t]*$/i

  # Returns [setting, text] where setting is true/false when the front
  # matter carries an `academic:` key (the block is stripped either way),
  # or nil when it does not (text untouched).
  def academic_front_matter(text)
    match = FRONT_MATTER.match(text)
    return [nil, text] unless match
    if match[1] =~ ACADEMIC_ON
      [true, match.post_match]
    elsif match[1] =~ ACADEMIC_OFF
      [false, match.post_match]
    else
      [nil, text]
    end
  end

  def env_academic?
    %w[1 true yes on].include?(ENV['TM_MARKDOWN_ACADEMIC']&.strip&.downcase)
  end

  # Explicit front matter wins over the environment default.
  def resolve_academic(text)
    setting, text = academic_front_matter(text)
    [setting.nil? ? env_academic? : setting, text]
  end

  def postprocess(html)
    mark_references_lists(mark_figure_notes(promote_figures(html)))
  end

  def promote_figures(html)
    html.gsub(%r{<p>\s*(<img\b[^>]*>)\s*</p>}) do
      whole = Regexp.last_match(0)
      img = Regexp.last_match(1)
      alt = img[/\balt="([^"]*)"/, 1]
      if alt.nil? || alt.strip.empty?
        whole
      else
        %(<figure class="#{FIGURE_CLASS}">#{img}<figcaption>#{alt}</figcaption></figure>)
      end
    end
  end

  def mark_figure_notes(html)
    html.gsub(%r{(<figure class="#{FIGURE_CLASS}">.*?</figure>\s*)<p>(?=(?:<em>Note\.</em>|Note\.))}m) do
      %(#{Regexp.last_match(1)}<p class="#{NOTE_CLASS}">)
    end
  end

  def mark_references_lists(html)
    html.gsub(%r{(<h[1-6][^>]*>\s*References\s*</h[1-6]>\s*)<ul>}i) do
      %(#{Regexp.last_match(1)}<ul class="#{REFERENCES_CLASS}">)
    end
  end

  def protect_symbols(html)
    html.gsub(SYMBOL) { "&#40;#{Regexp.last_match(1)}&#41;" }
  end

  def restore_symbols(html)
    html.gsub(SYMBOL_ENTITY) { "(#{Regexp.last_match(1)})" }
  end
end
