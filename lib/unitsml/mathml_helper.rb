# frozen_string_literal: true

module Unitsml
  module MathmlHelper
    module_function

    # Fiber-local switch: while Formula renders the root <math>, the internal
    # tree is built from MathmlNode objects (no Lutaml model per element) and
    # serialized by MathmlSerializer. Public per-node renderers outside that
    # window keep returning the Mml::V4 models.
    FAST_NODES_KEY = :unitsml_mathml_fast_nodes
    SIMPLE_XML = /\A<([A-Za-z][\w:-]*)>([^<&]*)<\/\1>\z/

    def fast_nodes?
      Thread.current[FAST_NODES_KEY]
    end

    def with_fast_nodes
      previous = Thread.current[FAST_NODES_KEY]
      Thread.current[FAST_NODES_KEY] = true
      yield
    ensure
      Thread.current[FAST_NODES_KEY] = previous
    end

    def mathml_order_marker(tag_name)
      return tag_name.to_sym if fast_nodes?

      Lutaml::Xml::Element.new("Element", tag_name.to_s)
    end

    def mml_v4_context
      ::Mml::V4::Configuration.context
    end

    def mml_v4_register_id
      mml_v4_context.id
    end

    def mml_v4_from_xml(klass_ref, xml)
      RactorXml.guard!("Unitsml::MathmlHelper.mml_v4_from_xml")
      return fast_node_from_xml(xml) if fast_nodes?

      mml_v4_class_for(klass_ref).from_xml(xml, register: mml_v4_register_id)
    end

    def mml_v4_new(klass_ref, **attributes)
      if fast_nodes?
        return MathmlNode.new(mathml_tag_name(klass_ref), attributes)
      end

      klass = mml_v4_class_for(klass_ref)
      coerce_mml_v4_collection_attributes!(klass, attributes)
      klass.new(**attributes, lutaml_register: mml_v4_register_id)
    end

    def mml_v4_with_content(instance, content)
      if fast_nodes? && instance.is_a?(MathmlNode)
        return instance.with_content(content)
      end

      attributes = instance.to_hash.transform_keys(&:to_sym)
      mml_v4_new(
        instance.class,
        **attributes,
        mml_v4_content_attribute(instance) => content,
      )
    end

    def mml_v4_class_for(klass_ref)
      return klass_ref if klass_ref.is_a?(Class)

      mml_v4_context.lookup_local(klass_ref.to_sym)
    end

    def mathml_tag_name(klass_ref)
      return klass_ref.to_sym unless klass_ref.is_a?(Class)

      name = klass_ref.name.to_s.split("::").last
      name.gsub(/([a-z\d])([A-Z])/, '\1-\2').downcase.to_sym
    end

    def fast_node_from_xml(xml)
      if (match = SIMPLE_XML.match(xml))
        return MathmlNode.new(match[1].to_sym, value: match[2])
      end

      fast_node_from_moxml(::Moxml.parse(xml).root)
    end

    def fast_node_from_moxml(element)
      values = {}
      order = []
      texts = []
      collect_moxml_children(element, values, order, texts)
      MathmlNode.new(
        element.name.to_sym,
        attrs: moxml_attributes(element),
        value: fast_node_text(values.empty?, texts),
        children: values,
        order: order,
      )
    end

    def collect_moxml_children(element, values, order, texts)
      element.children.each do |child|
        if child.element?
          node = fast_node_from_moxml(child)
          (values[node.tag] ||= []) << node
          order << node.tag
        else
          texts << child.text
        end
      end
    end

    def moxml_attributes(element)
      element.attributes.each_with_object({}) do |attr, attrs|
        name = attr.name.to_s
        next if name == "xmlns" || name.start_with?("xmlns:")

        attrs[name.to_sym] = attr.value unless attr.value.nil?
      end
    end

    def fast_node_text(leaf, texts)
      return nil if texts.empty?
      return texts.join if leaf

      non_blank = texts.reject { |text| text.strip.empty? }.join
      non_blank.empty? ? nil : non_blank
    end

    private

    def coerce_mml_v4_collection_attributes!(klass, attributes)
      return unless klass.is_a?(Class) && klass <= Lutaml::Model::Serializable

      attributes.each do |name, value|
        attribute = klass.attributes[name]
        attributes[name] = coerce_mml_v4_collection_value(attribute, value)
      end
    end

    def coerce_mml_v4_collection_value(attribute, value)
      return value unless attribute&.collection?
      return value if value.nil?
      return value if attribute.collection_instance?(value)

      attribute.build_collection(value)
    end

    def mml_v4_content_attribute(instance)
      register = instance.lutaml_register || mml_v4_register_id
      instance.class.mappings_for(:xml, register).content_mapping.to
    end
  end
end
