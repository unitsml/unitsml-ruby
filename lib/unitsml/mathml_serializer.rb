# frozen_string_literal: true

module Unitsml
  # Serializes a MathmlNode tree to the exact XML Mml::V4::Math#to_xml
  # produces for the trees unitsml builds: two-space indentation, attributes
  # in construction order, the MathML namespace on the root only, mixed
  # text escaping and `<tag/>` for empty elements.
  #
  # The result is the un-post-processed XML, like Mml's to_xml: Formula
  # applies its `&amp;` restoration to both paths identically.
  module MathmlSerializer
    NAMESPACE = "http://www.w3.org/1998/Math/MathML"

    # Mml::V4's XML mapping element order (CommonElements/Math/Mrow share
    # it). Unordered nodes emit their child elements in this order, which is
    # how Lutaml orders a mapping's mapped elements.
    ELEMENT_ORDER_NAMES = %w[
      mmultiscripts maligngroup malignmark munderover semantics mscarries
      mfraction mphantom menclose mlongdiv mpadded msubsup mscarry mfenced
      msgroup mglyph mstack munder mtable mstyle mspace msline merror msrow
      mfrac mover mroot mtext msqrt none mrow msub msup mi mo mn ms
    ].freeze
    ELEMENT_ORDER = ELEMENT_ORDER_NAMES.each_with_index.to_h do |name, index|
      [name.to_sym, index]
    end.freeze

    module_function

    def serialize(node)
      output = +""
      emit(node, output, 0, true)
      output
    end

    def emit(node, output, depth, root)
      tag = node.tag.to_s
      output << ("  " * depth) << "<" << tag
      output << %( xmlns="#{NAMESPACE}") if root && tag == "math"
      emit_attributes(node.attrs, output)
      children = child_nodes(node)
      if children.empty?
        emit_leaf(output, tag, content_text(node))
      else
        emit_container(output, tag, children, depth)
      end
    end

    def emit_attributes(attrs, output)
      attrs.each do |name, value|
        next if value.nil?

        output << " " << name.to_s << '="' << escape_attr(value.to_s) << '"'
      end
    end

    def emit_leaf(output, tag, content)
      if content.nil?
        output << "/>"
      else
        output << ">" << escape_text(content) << "</" << tag << ">"
      end
    end

    def emit_container(output, tag, children, depth)
      output << ">\n"
      children.each_with_index do |child, index|
        output << "\n" if index.positive?
        emit(child, output, depth + 1, false)
      end
      output << "\n" << ("  " * depth) << "</" << tag << ">"
    end

    def child_nodes(node)
      values = node.values
      return [] if values.empty? || values.values.all?(&:empty?)

      order = node.element_order
      if order && !order.empty?
        ordered_children(values, order)
      else
        mapped_children(values)
      end
    end

    def ordered_children(values, order)
      indexes = Hash.new(0)
      result = []
      order.each do |marker|
        child = next_ordered_child(marker, values, indexes)
        result << child if child
      end
      append_remaining(result, values, indexes)
    end

    def next_ordered_child(marker, values, indexes)
      tag = marker.respond_to?(:name) ? marker.name.to_sym : marker.to_sym
      list = values[tag]
      return nil unless list

      index = indexes[tag]
      child = list[index]
      return nil unless child

      indexes[tag] = index + 1
      child
    end

    def append_remaining(result, values, indexes)
      leftovers = values.filter_map do |tag, list|
        remaining = list[indexes[tag]..]
        [tag, remaining] if remaining && !remaining.empty?
      end
      return result if leftovers.empty?

      result + mapped_children(leftovers.to_h)
    end

    def mapped_children(values)
      values.keys.sort_by.with_index do |tag, index|
        [ELEMENT_ORDER.fetch(tag, ELEMENT_ORDER.size), index]
      end.flat_map { |tag| values[tag] }
    end

    def content_text(node)
      value = node.value
      return nil if value.nil?
      return value if value.is_a?(String)

      value.join
    end

    def escape_text(text)
      return text unless text.match?(/[&<>]/)

      text.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
    end

    def escape_attr(text)
      return text unless text.match?(/[&<>"]/)

      text.gsub("&", "&amp;").gsub("<", "&lt;")
        .gsub(">", "&gt;").gsub('"', "&quot;")
    end
  end
end
