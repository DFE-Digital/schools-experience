module Candidates::SchoolHelper
  include Schools::PlacementDatesHelper

  def format_school_address(school, separator = ", ")
    safe_join([
      school.address_1.presence,
      school.address_2.presence,
      school.address_3.presence,
      school.town.presence,
      school.county.presence,
      school.postcode.presence,
    ].compact, separator)
  end

  def format_school_subjects(school)
    filtered_subject_ids = filtered_subject_ids(params[:subjects])

    subjects = school.subjects.ordered_by_name.map do |subject|
      if subject.id.in? filtered_subject_ids
        tag.strong(subject.name)
      else
        subject.name
      end
    end

    if subjects.empty?
      'Not specified'
    else
      to_sentence subjects
    end
  end

  def format_school_subjects_list(school)
    subjects = school.subjects.ordered_by_name.map(&:name)

    return nil if subjects.empty?

    content_tag(:ul, class: "govuk-list govuk-list--bullet") do
      safe_join(subjects.map { |subject| content_tag(:li, subject) })
    end
  end

  def format_school_phases(school)
    tag.ul(class: 'govuk-list') do
      safe_join(school.phases.map { |p| tag.li(p.name) })
    end
  end

  def format_school_phases_compact(school)
    school.phases.map(&:name).join(", ")
  end

  def contents_list_item(name, link)
    content_tag(:li, class: "gem-c-contents-list__list-item gem-c-contents-list__list-item--dashed") do
      link_to(name, link, class: "gem-c-contents-list__link govuk-link--no-underline")
    end
  end

  def format_school_placement_locations(school)
    if !school.has_virtual_placements?
      placement_date_inschool_tag
    elsif school.has_inschool_placements?
      safe_join [
        "Both",
        placement_date_virtual_tag,
        "and",
        placement_date_inschool_tag
      ], " "
    else
      placement_date_virtual_tag
    end
  end

  def format_school_availability(availability_info)
    safe_format(availability_info)
  end

  def format_phases(school)
    school.phases.map(&:name).to_sentence
  end

  def describe_current_search(search, include_result_count: false)
    description = if search.location_name.present?
                    "near #{search.location_name}"
    elsif search.location.present?
                    "near #{search.location}"
    else
                    "matching #{search.query}"
    end

    return description unless include_result_count

    result_count = pluralize(number_with_delimiter(search.total_count), "result")
    "#{result_count} #{description}"
  end

  def show_lower_navigation?(count)
    count >= 10
  end

  def school_location_map(school, zoom: 10, described_by: nil)
    ajax_map(
      school.coordinates.latitude,
      school.coordinates.longitude,
      zoom: zoom,
      mapsize: [628, 420],
      title: school.name,
      description: format_school_address(school, tag.br),
      described_by: described_by
    )
  end

  def gias_school_url(urn)
    "https://get-information-schools.service.gov.uk/Establishments/Establishment/Details/#{urn}"
  end

  def ofsted_report_url(urn)
    "http://www.ofsted.gov.uk/oxedu_providers/full/(urn)/#{urn}"
  end

  def performance_report_url(urn)
    "https://www.compare-school-performance.service.gov.uk/school/#{urn}"
  end

  def cleanup_school_url(url)
    if url.blank?
      '#'
    elsif url.match? %(:)
      url
    elsif url.match? %r{.*@.*}
      "mailto:#{url}"
    else
      "http://#{url}"
    end
  end

  def school_new_search_params
    params.permit(:location, :latitude, :longitude).reject { |_, v| v.blank? }
  end

  def dlist_item(key, attrs = {}, &block)
    classes = ['govuk-summary-list__row', attrs[:class]].flatten.compact.join(' ')
    tag.div(**attrs.merge(class: classes)) do
      tag.dt(key, class: 'govuk-summary-list__key') +
        tag.dd(class: 'govuk-summary-list__value', &block)
    end
  end

  def content_or_msg(content, msg = nil)
    if block_given?
      msg = yield
    elsif msg
      msg = tag.em(msg)
    end

    content.presence || msg
  end

  def start_request_link(school, opts = {})
    return registration_step_path(school, registration_root_step(school), **opts) if Feature.enabled?(:registration_wizard)

    if school.availability_preference_fixed?
      new_candidates_school_registrations_subject_and_date_information_path(school, opts)
    else
      new_candidates_school_registrations_personal_information_path(school, opts)
    end
  end

  def registration_root_step(school)
    Candidates::Registration::Wizard.new(registration: Candidates::Registration.new(school: school)).root_step
  end

  def registration_step_path(school, step, **options)
    candidates_school_registration_step_path(school, step.to_s.tr("_", "-"), **options)
  end

  def split_to_list(content)
    return nil if content.nil?

    items = content.split("\n").reject(&:blank?)

    return nil if items.blank?

    tag.ul(class: 'govuk-list govuk-list--bullet') do
      safe_join(items.map { |req| tag.li(req) })
    end
  end

private

  def filtered_subject_ids(subject_ids)
    return [] unless subject_ids&.any?

    subject_ids.reject(&:blank?).map(&:to_i)
  end
end
