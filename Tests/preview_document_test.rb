# Run with: ruby Tests/preview_document_test.rb
# Exercises the rendered-HTML post-processing alone — no Redcarpet, no gem store.
require "minitest/autorun"
require File.expand_path("../Support/lib/preview_document", __dir__)

class PreviewDocumentTest < Minitest::Test
  FIGURE = %(<figure class="md-figure"><img src="fig.png" alt="Figure 1: A caption"><figcaption>Figure 1: A caption</figcaption></figure>)

  def test_standalone_image_with_alt_becomes_a_figure_with_caption
    html = %(<p><img src="fig.png" alt="Figure 1: A caption"></p>)
    assert_equal FIGURE, PreviewDocument.postprocess(html)
  end

  def test_standalone_image_keeps_an_explicit_title_on_the_img
    html = %(<p><img src="fig.png" alt="Caption" title="Title"></p>)
    assert_equal %(<figure class="md-figure"><img src="fig.png" alt="Caption" title="Title"><figcaption>Caption</figcaption></figure>),
                 PreviewDocument.postprocess(html)
  end

  def test_inline_image_inside_a_paragraph_is_untouched
    html = %(<p>Text <img src="fig.png" alt="Caption"> more text.</p>)
    assert_equal html, PreviewDocument.postprocess(html)
  end

  def test_images_without_alt_text_are_untouched
    [%(<p><img src="fig.png" alt=""></p>), %(<p><img src="fig.png" alt=" "></p>), %(<p><img src="fig.png"></p>)].each do |html|
      assert_equal html, PreviewDocument.postprocess(html), html
    end
  end

  def test_a_paragraph_with_two_images_is_untouched
    html = %(<p><img src="a.png" alt="One"> <img src="b.png" alt="Two"></p>)
    assert_equal html, PreviewDocument.postprocess(html)
  end

  def test_note_paragraph_after_a_figure_gets_the_note_class
    html = %(#{FIGURE}\n\n<p><em>Note.</em> Under the figure.</p>)
    assert_includes PreviewDocument.postprocess(html), %(<p class="md-figure-note"><em>Note.</em> Under the figure.</p>)
  end

  def test_plain_note_paragraph_after_a_figure_gets_the_note_class
    html = %(#{FIGURE}\n<p>Note. Under the figure.</p>)
    assert_includes PreviewDocument.postprocess(html), %(<p class="md-figure-note">Note. Under the figure.</p>)
  end

  def test_note_paragraph_elsewhere_and_other_paragraphs_after_figures_are_untouched
    html = %(<p><em>Note.</em> No figure before this.</p>\n#{FIGURE}\n<p>Ordinary text.</p>)
    out = PreviewDocument.postprocess(html)
    refute_includes out, "md-figure-note"
  end

  def test_list_after_a_references_heading_gets_the_references_class
    html = %(<h2 id="references">References</h2>\n\n<ul>\n<li>An entry.</li>\n</ul>)
    assert_includes PreviewDocument.postprocess(html), %(<ul class="md-references">)
  end

  def test_lists_after_other_headings_are_untouched
    html = %(<h2 id="notes">Notes</h2>\n<ul>\n<li>An item.</li>\n</ul>)
    assert_equal html, PreviewDocument.postprocess(html)
  end

  def test_paragraph_after_a_references_heading_is_untouched
    html = %(<h1>References</h1>\n<p>Text.</p>)
    assert_equal html, PreviewDocument.postprocess(html)
  end

  def test_protect_symbols_hides_only_the_symbol_tokens
    protected_html = PreviewDocument.protect_symbols("Items (a) and (b) and (c); also (r), (tm), (C), (TM). Year (2020).")
    refute_includes protected_html, "(c)"
    refute_includes protected_html, "(r)"
    refute_includes protected_html, "(tm)"
    assert_includes protected_html, "(a)"
    assert_includes protected_html, "(b)"
    assert_includes protected_html, "(2020)"
  end

  def test_restore_symbols_round_trips_protection
    original = "Items (a), (b) and (c); (r), (tm), (C), (R), (TM), (Tm)."
    assert_equal original, PreviewDocument.restore_symbols(PreviewDocument.protect_symbols(original))
  end
  def test_academic_front_matter_opts_in_and_is_stripped
    academic, text = PreviewDocument.academic_front_matter("---\nacademic: true\n---\n# Title\n")
    assert_equal true, academic
    assert_equal "# Title\n", text
  end

  def test_documents_without_academic_front_matter_are_untouched
    reversed = "# Title\n"
    setting, text = PreviewDocument.academic_front_matter(reversed)
    assert_nil setting
    assert_equal reversed, text

    other = "---\ntitle: Notes\n---\n# Title\n"
    setting, text = PreviewDocument.academic_front_matter(other)
    assert_nil setting
    assert_equal other, text
  end

  def test_academic_false_front_matter_is_explicit_and_stripped
    setting, text = PreviewDocument.academic_front_matter("---\nacademic: false\n---\n# Title\n")
    assert_equal false, setting
    assert_equal "# Title\n", text
  end

  def test_resolve_academic_env_default_and_front_matter_precedence
    plain = "# Title\n"
    begin
      ENV.delete('TM_MARKDOWN_ACADEMIC')
      assert_equal [false, plain], PreviewDocument.resolve_academic(plain)
      assert_equal [true, "# Title\n"], PreviewDocument.resolve_academic("---\nacademic: true\n---\n# Title\n")

      ENV['TM_MARKDOWN_ACADEMIC'] = '1'
      assert_equal [true, plain], PreviewDocument.resolve_academic(plain)
      # Explicit front matter wins over the environment, both ways.
      assert_equal [false, "# Title\n"], PreviewDocument.resolve_academic("---\nacademic: false\n---\n# Title\n")
      assert_equal [true, "# Title\n"], PreviewDocument.resolve_academic("---\nacademic: true\n---\n# Title\n")

      ENV['TM_MARKDOWN_ACADEMIC'] = '0'
      assert_equal [false, plain], PreviewDocument.resolve_academic(plain)
    ensure
      ENV.delete('TM_MARKDOWN_ACADEMIC')
    end
  end

end
