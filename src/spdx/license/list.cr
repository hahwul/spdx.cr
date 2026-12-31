require "./data"

module Spdx
  module LicenseList
    extend self

    @@licenses : Array(License)?
    @@exceptions : Array(LicenseException)?
    @@license_map : Hash(String, License)?
    @@exception_map : Hash(String, LicenseException)?

    def licenses : Array(License)
      @@licenses ||= LICENSE_DATA.map do |d|
        License.new(
          id: d[:id],
          name: d[:name],
          osi_approved: d[:osi_approved],
          fsf_libre: d[:fsf_libre],
          deprecated: d[:deprecated]
        )
      end
    end

    def exceptions : Array(LicenseException)
      @@exceptions ||= EXCEPTION_DATA.map do |d|
        LicenseException.new(
          id: d[:id],
          name: d[:name],
          deprecated: d[:deprecated]
        )
      end
    end

    private def license_map : Hash(String, License)
      @@license_map ||= licenses.each_with_object({} of String => License) do |lic, map|
        map[lic.id.downcase] = lic
      end
    end

    private def exception_map : Hash(String, LicenseException)
      @@exception_map ||= exceptions.each_with_object({} of String => LicenseException) do |exc, map|
        map[exc.id.downcase] = exc
      end
    end

    # Returns the case-insensitive match, or nil for an unknown ID.
    def find_license?(id : String) : License?
      license_map[id.downcase]?
    end

    def find_license(id : String) : License
      find_license?(id) || raise UnknownLicenseError.new(id)
    end

    def license?(id : String) : Bool
      !find_license?(id).nil?
    end

    # Returns the case-insensitive match, or nil for an unknown ID.
    def find_exception?(id : String) : LicenseException?
      exception_map[id.downcase]?
    end

    def find_exception(id : String) : LicenseException
      find_exception?(id) || raise UnknownExceptionError.new(id)
    end

    def exception?(id : String) : Bool
      !find_exception?(id).nil?
    end

    # The query is already lowercased. Scan short ASCII patterns in
    # place, keeping Unicode folding and long substring searches in String.
    private def includes_folded?(text : String, query : String) : Bool
      return true if query.empty?
      unless query.bytesize <= 32 && text.ascii_only?
        return text.downcase.includes?(query)
      end

      first = query.byte_at(0)
      limit = text.bytesize - query.bytesize
      start = 0
      while start <= limit
        if text.byte_at(start).chr.downcase(:ascii).ord == first
          offset = 1
          while offset < query.bytesize && text.byte_at(start + offset).chr.downcase(:ascii).ord == query.byte_at(offset)
            offset += 1
          end
          return true if offset == query.bytesize
        end
        start += 1
      end
      false
    end

    def search(query : String) : Array(License)
      q = query.downcase
      licenses.select do |lic|
        includes_folded?(lic.id, q) || includes_folded?(lic.name, q)
      end
    end

    def search_exceptions(query : String) : Array(LicenseException)
      q = query.downcase
      exceptions.select do |exc|
        includes_folded?(exc.id, q) || includes_folded?(exc.name, q)
      end
    end

    # The SPDX License List version this embedded data was generated from.
    def version : String
      LICENSE_LIST_VERSION
    end

    def osi_approved : Array(License)
      licenses.select(&.osi_approved?)
    end

    def fsf_libre : Array(License)
      licenses.select(&.fsf_libre?)
    end
  end
end
