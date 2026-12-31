classdef Metadata < ni.types.internal.DynamicProps
	methods (Access = public, Static)
		function this = decode (xmlNode)
			xmlNode = getChildren(xmlNode, "MetaData", "scalarOrEmpty");
			if ~isempty(xmlNode)
				xmlNode = getChildren(xmlNode, "MD");
			end
			name	= getChildValue(xmlNode, "Name", DataType="string");
			value	= arrayfun(@(x)getChildValue(x, "Value"), xmlNode, UniformOutput=false);
			this	= ni.types.Metadata;
			this	= setProperty(this, name, value);
		end
	end
	
	methods (Access = public, Sealed)
		function [name, val] = encode (this)
			fn = fieldnames(this);
			if isempty(fn)
				name = "";
				val = [];
			else
				name = "MetaData";
				val = cellfun(@(x)join(string(x)), getProperty(this, fn), UniformOutput=false);
				val = struct('Name', fn, 'Value', val);
				val = struct('MD',val);
			end
		end
	end
	
	methods (Access = protected)
		function flag = autoDefine (~)
			flag = true;
		end
	end
end
